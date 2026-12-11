// La vie du jeu : une semaine (entraînement, matchs, blessures, finances), puis la fin de
// saison (montées et descentes, vieillissement, retraites, jeunes, budgets).
import 'dart:math';
import 'joueur.dart';
import 'club.dart';
import 'monde.dart';
import 'creation.dart';
import 'calendrier.dart';
import 'coupes.dart';
import 'departs.dart';
import 'memoire.dart';
import 'extras.dart';
import 'carriere.dart';
import 'transferts.dart';
import 'amateurs.dart';
import 'cellule.dart';
import 'jeunes.dart';
import 'supporters.dart';
import 'europe.dart';
import '../moteur.dart' show Match, Camp, detailDuMatch;
import 'rapport.dart' show texteRapport;

// ------------------------------------------------------------------ feuille de match

// Les joueurs disponibles d'un club, les meilleurs d'abord, dans la limite de la feuille.
List<Joueur> feuilleDe(Monde m, int c) {
  final eff = m.effectifDe(c).where((j) => j.disponible && !j.reserve).toList();
  final club = m.clubs[c];
  final taille = tailleFeuille(m.niveauClub(c));
  final choisis = <Joueur>[];
  // D'abord les titulaires choisis par l'entraîneur, leurs relais, les défenseurs des rotations et les premiers spécialistes des 7 m, puis deux joueurs par poste, puis le reste.
  final specialistes7 = [
    for (final l in [club.tireurs7, club.gardiens7]) ...l.map((x) => x.$1).where((id) => eff.any((j) => j.id == id)).take(1)
  ];
  for (final id in [...club.titulaires, for (final v in club.partage.values) v.$1, if (!club.rotationsAuto) ...club.rotations.values, ...specialistes7]) {
    final j = eff.where((x) => x.id == id).firstOrNull;
    if (j != null && !choisis.contains(j)) choisis.add(j);
  }
  // Un joueur par poste, puis le meilleur défenseur spécialiste (sinon, avec deux joueurs par poste,
  // la feuille était pleine et il ne jouait jamais), puis un deuxième joueur par poste.
  for (final n in [1, 2]) {
    for (final p in ordrePostes) {
      final l = eff.where((j) => j.poste == p && !choisis.contains(j)).toList()
        ..sort((a, b) => (b.note * b.condition).compareTo(a.note * a.condition));
      choisis.addAll(l.take(max(0, n - choisis.where((j) => j.poste == p).length)));
    }
    if (n == 1) {
      final def = eff.where((j) => j.poste == Poste.def && !choisis.contains(j)).toList()
        ..sort((a, b) => b.note.compareTo(a.note));
      if (def.isNotEmpty && !choisis.any((j) => j.poste == Poste.def)) choisis.add(def.first);
    }
  }
  final reste = eff.where((j) => !choisis.contains(j)).toList()
    ..sort((a, b) => b.note.compareTo(a.note));
  choisis.addAll(reste);
  return choisis.take(taille).toList();
}

const couleursClubs = [
  0xFF1E88E5, 0xFFE53935, 0xFF43A047, 0xFFFDD835, 0xFF8E24AA, 0xFFFB8C00, 0xFF00ACC1,
  0xFF880E4F, 0xFF283593, 0xFF6D4C41, 0xFFEC407A, 0xFFECEFF1, 0xFF455A64, 0xFF7CB342,
];

int couleurClub(Club c) => couleursClubs[c.graine % couleursClubs.length];

// Fait de [j] le titulaire de son poste. S'il était son relais, les rôles s'inversent.
void nommerTitulaire(Monde m, Joueur j) {
  final c = m.monClub;
  final ancien = campDe(m, m.moi).terrain[j.poste];
  c.titulaires.removeWhere((id) => c.effectif!.any((x) => x.id == id && (c.postesTitulaires[id] ?? x.poste) == j.poste));
  c.postesTitulaires.remove(j.id);
  c.titulaires.add(j.id);
  final v = c.partage[j.poste];
  if (v != null && v.$1 == j.id) {
    if (ancien != null && ancien != j) {
      c.partage[j.poste] = (ancien.id, v.$2);
    } else {
      c.partage.remove(j.poste);
    }
  }
}

// Partage du temps de jeu au poste [p] ; le titulaire actuel est confirmé pour que le partage tienne.
void partagerTemps(Monde m, Poste p, Joueur titulaire, Joueur relais, int partTitulaire) {
  final c = m.monClub;
  if (titulaire.poste == p && !c.titulaires.contains(titulaire.id)) {
    c.titulaires.removeWhere((id) => c.effectif!.any((x) => x.id == id && x.poste == p));
    c.titulaires.add(titulaire.id);
  }
  c.partage[p] = (relais.id, partTitulaire);
}

// Donne à l'équipe du jour les listes de tireurs et de gardiens pour les jets de 7 m.
void regler7m(Camp camp, Club club) {
  List<(Joueur, int)> l(List<(int, int)> ids) => [for (final (id, n) in ids) for (final j in camp.feuille) if (j.id == id) (j, n)];
  camp.tireurs7 = l(club.tireurs7);
  camp.gardiens7 = l(club.gardiens7);
  camp.suite7 = club.suite7;
}

// L'entraîneur parle à un joueur entre deux matchs (une fois par semaine). Rend sa réaction.
bool peutParler(Monde m, Joueur j) => j.discussion != m.saison * 100 + m.semaine;
String parlerA(Monde m, Joueur j, Discours d) {
  var (e, texte) = reactionDiscours(j, d, j.derniereNote);
  final cle = m.saison * 100 + m.semaine;
  // À force de lui parler sans arrêt, les mots portent moins.
  if (e > 0 && cle - j.discussion < 3) {
    e /= 2;
    texte += ' Mais à force d\'en parler, l\'effet s\'use.';
  }
  j.discussion = cle;
  j.elan = e * 0.03;
  j.moral = (j.moral + e * (d == Discours.recadrer && e > 0 ? 3 : 8)).round().clamp(0, 100);
  return texte;
}

Camp campDe(Monde m, int c) {
  final club = m.clubs[c];
  final f = feuilleDe(m, c);
  final tit = [for (final id in club.titulaires) ...f.where((j) => j.id == id)];
  final niv = m.niveauClub(c);
  final base = maitriseDeBase(niv, club.graine);
  // Séances vidéo : un petit plus collectif en match.
  final video = min(2, club.seances.where((s) => s == Seance.video).length) * 0.04;
  final camp = Camp(club.nom, couleurClub(club), f, club.tactique.copie(),
      titulaires: tit, postesChoisis: c == m.moi ? club.postesTitulaires : const {}, cohesion: c == m.moi ? club.cohesion / 100 : 0.7,
      // Plus de maîtrise des systèmes à travailler : la même, selon le niveau, pour toutes les équipes.
      maitriseDef: base / 100 + video,
      maitriseAtt: base / 100 + video,
      poids: poidsCollectif(niv),
      vivacite: niv <= 2 ? 1.1 : niv <= 5 ? 1.03 : 1.0);
  regler7m(camp, club);
  // Séances de préparation au programme de la semaine (les clubs de l'ordinateur : une demi en moyenne).
  if (c == m.moi) {
    double n(Seance x) => club.seances.isEmpty ? (club.theme == x ? 1.0 : 0.0) : min(2, club.seances.where((s) => s == x).length).toDouble();
    camp
      ..prepaDef = n(Seance.automatismesDef)
      ..prepaComb = n(Seance.automatismesAtt)
      ..prepaNum = n(Seance.tactique);
  }
  if (!club.rotationsAuto) {
    camp.enDefense.clear();
    club.rotations.forEach((p, id) {
      final j = f.where((x) => x.id == id).firstOrNull;
      if (j != null && j.poste != Poste.gb) camp.enDefense[p] = j;
    });
    camp.placesDef.addAll(club.placesDef);
  }
  club.partage.forEach((p, v) {
    final tit = camp.terrain[p];
    final dbl = f.where((j) => j.id == v.$1).firstOrNull;
    if (tit != null && dbl != null && dbl != tit) camp.partage[p] = (tit, dbl, v.$2 / 100);
  });
  return camp;
}

// L'équipe qui joue : l'effectif du club pour l'équipe première ; pour une réserve,
// un effectif à part, de son niveau (toujours le même grâce à la graine).
Camp campDeEquipe(Monde m, int e) {
  final q = m.equipes[e];
  if (q.numero == 1) return campDe(m, q.club);
  final club = m.clubs[q.club];
  final niv = m.niveauDe(e);
  final eff = genererEffectif(Random(club.graine * 31 + q.numero), q.force, niv, m.saison, null);
  final base = maitriseDeBase(niv, club.graine + q.numero) / 100;
  return Camp(m.nomEquipe(e), couleurClub(club), eff.take(tailleFeuille(niv)).toList(), club.tactique.copie(),
      maitriseDef: base, maitriseAtt: base, poids: poidsCollectif(niv));
}

// ------------------------------------------------------------------ après un match détaillé

void enregistrerMatch(Monde m, Match match, Random r) {
  for (final camp in [match.a, match.b]) {
    for (final j in camp.feuille) {
      final s = match.stats[j]!;
      if (!s.aJoue) continue;
      j.elan = 0;
      j.matchs++;
      j.carriereMatchs++;
      j.buts += s.buts;
      j.carriereButs += s.buts;
      j.arrets += s.arrets;
      j.exclusions += s.exclusions;
      final note = s.note(j);
      j.sommeNotes += note == 0 ? 6 : note; // entré trop peu de temps : note neutre
      if (note > 0) j.derniereNote = note;
      j.detail.ajouter(detailDuMatch(match, j));
      final perte = (s.minutes / 60) * (22 - j.v(Attr.endurance) * 0.5);
      j.forme = max(20, j.forme - perte.round());
      progresEnMatch(j, s.minutes);
    }
  }
  memoriserMatch(m, match);
  // Le rapport du staff, pour mon équipe.
  final moi = [match.a, match.b].where((c) => c.feuille.any((j) => m.monClub.effectif?.contains(j) ?? false)).firstOrNull;
  if (moi != null) {
    final adv = identical(moi, match.a) ? match.b : match.a;
    final (pour, contre) = identical(moi, match.a) ? (match.scoreA, match.scoreB) : (match.scoreB, match.scoreA);
    m.message('Rapport du staff : ${moi.nom} $pour - $contre ${adv.nom}', texteRapport(match, moi));
  }
  for (final j in match.blesses) {
    final club = m.clubs.where((c) => c.effectif?.contains(j) ?? false).firstOrNull;
    blesser(j, club, r, m, serieuse: match.serieuses.contains(j));
  }
  for (final j in match.touches) {
    final club = m.clubs.where((c) => c.effectif?.contains(j) ?? false).firstOrNull;
    blesser(j, club, r, m, serieuse: false);
  }
}

// [serieuse] : gravité déjà connue (blessure en match) ; sinon elle est tirée au sort.
void blesser(Joueur j, Club? club, Random r, Monde m, {bool? serieuse}) {
  final medecin = club?.effet(Role.medecin) ?? 0;
  final kine = club?.effet(Role.kine) ?? 0;
  final infirmerie = (club?.palier(Inst.infirmerie) ?? 0) / 5;
  final grave = 0.08 * (1 - medecin * 0.5);
  final x = switch (serieuse) {
    null => r.nextDouble(),
    true => r.nextDouble() * (grave + 0.22),
    false => 1.0,
  };
  final gravite = x < grave ? Gravite.grave : x < grave + 0.22 ? Gravite.moyenne : Gravite.legere;
  var types = [for (var i = 0; i < typesBlessure.length; i++) if (typesBlessure[i].gravite == gravite) i];
  // Rechute : une zone déjà touchée a de bonnes chances de lâcher de nouveau.
  final zf = j.zoneFragile ?? (j.zonesBlessees.indexWhere((z) => z > 0));
  var rechute = false;
  if (zf >= 0 && r.nextDouble() < 0.25 + j.zonesBlessees[zf] * 0.12) {
    final memeZone = [for (var i = 0; i < typesBlessure.length; i++) if (zoneDeBlessure[i] == zf) i];
    final memeGravite = types.where(memeZone.contains).toList();
    if (memeGravite.isNotEmpty || serieuse == null) {
      types = memeGravite.isNotEmpty ? memeGravite : memeZone;
      rechute = true;
    }
  }
  final t = types[r.nextInt(types.length)];
  final info = typesBlessure[t];
  final zone = zoneDeBlessure[t];
  final deja = j.zonesBlessees[zone];
  final duree = (info.minSem + r.nextInt(info.maxSem - info.minSem + 1)) *
      (1 - kine * 0.25 - infirmerie * 0.15) * (1 + deja * 0.15);
  j.zonesBlessees[zone] = min(6, deja + (info.gravite == Gravite.legere ? 1 : 2));
  j.blessure = Blessure(t, max(1, duree.round()) + 1); // +1 : la semaine en cours
  if (club != null && club.idx == m.moi) {
    m.message('Blessure : ${j.complet}',
        '${j.complet} souffre de : ${info.nom.toLowerCase()}. '
        'Indisponible environ ${j.blessure!.semaines} semaine${j.blessure!.semaines > 1 ? 's' : ''}.'
        '${rechute && deja > 0 ? ' Encore ${zonesCorps[zone] == 'épaule' || zonesCorps[zone] == 'main' || zonesCorps[zone] == 'cheville' || zonesCorps[zone] == 'cuisse' ? 'la' : 'le'} ${zonesCorps[zone]} : le médecin parle d\'une fragilité qui s\'installe.' : ''}');
  }
}

// ------------------------------------------------------------------ progrès en match

// Jouer en équipe première fait progresser un jeune bien plus vite que l'entraînement seul : un match
// complet vaut à peu près une semaine d'entraînement de plus, sur les qualités de son poste.
// Rien pour la réserve ni pour les -18 ans (ils ne jouent pas les matchs de l'équipe première).
void progresEnMatch(Joueur j, double minutes) {
  if (j.age > 23 || minutes <= 0) return;
  final reste = ((j.potentiel - j.note) / 1.5).clamp(0.0, 1.0);
  if (reste <= 0) return;
  final f = (j.age <= 19 ? 1.0 : j.age <= 21 ? 0.75 : 0.4) * min(1.0, minutes / 50) * reste * (j.apprentissage / 12) * j.infoP.progression;
  final w = poidsPoste(j.poste);
  final total = w.values.fold(0.0, (a, b) => a + b);
  w.forEach((a, x) {
    final i = a.index;
    j.progresFins[i] += 0.09 * f * x / total * w.length;
    while (j.progresFins[i] >= 1 && j.a[i] < 20) {
      j.a[i]++;
      j.progresFins[i] -= 1;
    }
    j.progresFins[i] = j.progresFins[i].clamp(-1.0, 1.0);
  });
}

// ------------------------------------------------------------------ entraînement

double _facteurAge(int age) => age <= 19
    ? 1.6
    : age <= 21
        ? 1.3
        : age <= 24
            ? 1.0
            : age <= 27
                ? 0.6
                : age <= 30
                    ? 0.3
                    : 0.1;

const _physiques = [Attr.vitesse, Attr.endurance, Attr.force, Attr.detente];

// Ce qu'une séance apporte à une caractéristique (1 = séance équilibrée).
double _effetSeance(Seance s, Attr a) => switch (s) {
      Seance.equilibre => 1,
      Seance.opposition => 0.95,
      Seance.recuperation => 0.15,
      Seance.cohesion => 0.2,
      _ => attrsTheme[s]!.contains(a) ? (attrsTheme[s]!.length <= 2 ? 2.8 : 2.2) : 0.6,
    };

void entrainer(Club c, Random r, {double semaines = 1, double bonus = 1}) {
  final eff = c.effectif;
  if (eff == null) return;
  for (final j in eff) {
    if (semaines < 5) j.repere ??= [...j.a];
    if (!j.disponible) continue;
    final progres = progresParSemaine(c, j);
    progres.forEach((a, x) {
      final i = a.index;
      j.progresFins[i] += (x.$1 * bonus - x.$2) * semaines;
      while (j.progresFins[i] >= 1 && j.a[i] < 20) {
        j.a[i]++;
        j.progresFins[i] -= 1;
      }
      while (j.progresFins[i] <= -1 && j.a[i] > 1) {
        j.a[i]--;
        j.progresFins[i] += 1;
      }
      j.progresFins[i] = j.progresFins[i].clamp(-1.0, 1.0);
    });
  }
}

// Ce que l'entraînement actuel apporte à un joueur en une semaine, qualité par qualité :
// (points gagnés, points perdus avec l'âge).
// Un club qui s'entraîne plus fait progresser plus vite (1 : un club de Nationale 3).
double rythmeClub(Club c) => const {2: 0.7, 3: 0.85, 4: 1.0, 6: 1.25}[c.seancesSemaine] ?? 1.0;

Map<Attr, (double, double)> progresParSemaine(Club c, Joueur j) {
  final intensite = switch (c.intensite) {
    Intensite.legere => 0.7,
    Intensite.normale => 1.0,
    Intensite.forte => 1.3,
  };
  final adj = c.effet(Role.adjoint), gbCoach = c.effet(Role.gardiens), prep = c.effet(Role.preparateur);
  final muscu = c.palier(Inst.musculation) / 5;
  final seances = c.semaineType;
  // Une semaine variée fait un peu mieux progresser ; répéter la même séance lasse.
  final variete = seances.length < 2 ? 1.0 : 0.92 + 0.16 * (seances.toSet().length - 1) / (seances.length - 1);
  // [nbSeances] : deux séances par semaine chez les petits, six chez les pros.
  final base = 0.034 * rythmeClub(c) * _facteurAge(j.age) * (j.apprentissage / 12) * j.infoP.progression;
  // Plus il approche de son plafond, plus c'est lent.
  final reste = ((j.potentiel - j.note) / 1.5).clamp(0.06, 1.0);
  final boude = c.partBoudee(j);
  final prog = c.programmes[j.id];
  final res = <Attr, (double, double)>{};
  for (final a in Attr.values) {
    if (attrsGardien.contains(a) != (j.poste == Poste.gb) && attrsGardien.contains(a)) continue;
    var g = base;
    g *= seances.fold(0.0, (s, x) => s + _effetSeance(x, a)) / seances.length * variete;
    if (c.travailIndiv[j.id] == a) g *= 2.5;
    if (prog != null) {
      final vises = infoProgramme[prog]!.$2;
      if (vises.contains(a)) g *= vises.length <= 2 ? 2.0 : 1.7;
      if (prog == Programme.doubleSeance) g *= 1.35;
      if (prog == Programme.prevention) g *= 0.85;
      if (prog == Programme.allege) g *= 0.6;
    }
    // Le joueur traîne des pieds quand on travaille ce qu'il n'aime pas.
    g *= 1 - 0.6 * boude;
    g *= attrsGardien.contains(a) ? 0.7 + gbCoach * 0.8 : 0.75 + adj * 0.5;
    if (_physiques.contains(a)) g *= 1 + prep * 0.4 + muscu * 0.3;
    g *= intensite;
    g *= reste;
    // Déclin avec l'âge : le physique d'abord, plus tard pour les gardiens.
    var perte = 0.0;
    final seuil = j.poste == Poste.gb ? 32 : 29;
    if (j.age > seuil && (_physiques.contains(a) || attrsGardien.contains(a))) {
      perte = 0.006 * pow(j.age - seuil, 1.4) * (1 - prep * 0.3);
    }
    res[a] = (g, perte);
  }
  return res;
}

// ------------------------------------------------------------------ préparation de reprise

// Une semaine de préparation : on retrouve la forme, on travaille, on intègre les recrues.
void semainePreparation(Monde m, Random r) {
  if (m.prepa <= 0) return;
  m.prepa--;
  m.amicalCetteSemaine = false;
  final c = m.monClub;
  entrainer(c, r, semaines: 1.2, bonus: m.niveauClub(m.moi) >= 6 ? 1.12 : 1);
  travailTactique(c, match: false);
  petitesAnnonces(m, r);
  mutationsProfessionnelles(m, r);
  for (final j in m.effectifDe(m.moi)) {
    if (j.blessure != null) {
      j.blessure!.semaines--;
      if (j.blessure!.semaines <= 0) j.blessure = null;
      continue;
    }
    j.forme = min(100, j.forme + 7 + (c.effet(Role.preparateur) * 5).round());
    final risque = (c.intensite == Intensite.forte ? 0.006 : 0.003) * (1.5 - j.robustesse / 20);
    if (r.nextDouble() < risque) blesser(j, c, r, m);
  }
  c.cohesion = min(100, c.cohesion + 3);
  offresDesAutres(m, r);
  avancerCellule(m, r);
  solliciterPepites(m, r);
  _financesSemaine(m, r);
  _chantier(m);
  if (m.prepa == 0) m.message('Fin de la préparation', 'Le groupe est prêt. Le championnat peut commencer !');
}

// ------------------------------------------------------------------ trêves et stages intensifs

// Une semaine de trêve : on se soigne, on souffle. Les adversaires récupèrent aussi.
// Ni dépenses ni recettes : le budget de la saison est prévu pour les semaines de match.
void _semaineDeTreve(Monde m, Random r, {double entrainement = 0}) {
  final c = m.monClub;
  if (entrainement > 0) entrainer(c, r, semaines: entrainement, bonus: m.niveauClub(m.moi) >= 6 ? 1.12 : 1);
  for (final x in m.clubs) {
    if (x.idx == m.moi || x.effectif != null) _blessuresEtForme(m, x, r, monClub: x.idx == m.moi);
  }
  avancerCellule(m, r);
  _chantier(m);
  m.treve--;
}

void passerTreve(Monde m, Random r, {bool repos = false}) {
  if (m.coupesEnAttente) avancerCoupes(m, r);
  m.effectifDe(m.moi);
  while (m.treve > 0) {
    _semaineDeTreve(m, r, entrainement: repos ? 0 : 0.5);
    if (!repos) continue;
    for (final j in m.monClub.effectif!.where((j) => j.disponible)) {
      j.forme = min(100, j.forme + 10);
      j.moral = min(100, j.moral + 3);
    }
  }
}

bool peutFaireStage(Monde m) => !m.coupesEnAttente && !m.stageFait && semainesSansMatch(m) >= 2;

// Deux semaines : 3 jours de vacances, une semaine de stage, puis du repos. Renvoie le bilan.
String stageIntensif(Monde m, String theme, Random r) {
  final c = m.monClub;
  final eff = m.effectifDe(m.moi);
  final niv = m.niveauClub(m.moi);
  final cout = coutStage(niv);
  if (!peutFaireStage(m)) return 'Il faut au moins deux semaines sans match, et un seul stage par creux.';
  if (c.solde < cout) return 'Le club ne peut pas payer ce stage ($cout €).';
  final enTreve = m.treve > 0, enPrepa = m.prepa > 0;
  c.solde -= cout;
  // 1. Trois jours de vacances.
  final presents = eff.where((j) => j.disponible).toList();
  for (final j in presents) {
    j.moral = min(100, j.moral + 4);
    j.forme = min(100, j.forme + 6);
  }
  // 2. Le stage : le programme du thème remplace la semaine habituelle.
  final points = eff.fold(0, (s, j) => s + j.a.fold(0, (x, y) => x + y));
  final habituelles = [...c.seances];
  c.seances = [...themesStage[theme]!.$2];
  // Hors trêve, les deux semaines du calendrier comptent aussi leur entraînement habituel.
  entrainer(c, r, semaines: enTreve ? 3 : 1, bonus: niv >= 6 ? 1.12 : 1);
  travailTactique(c, match: false);
  travailTactique(c, match: false);
  c.seances = habituelles;
  final gagnes = eff.fold(0, (s, j) => s + j.a.fold(0, (x, y) => x + y)) - points;
  final groupe = theme == 'Cohésion';
  c.cohesion = min(100, c.cohesion + (groupe ? 18 : 8));
  final blesses = <Joueur>[];
  for (final j in presents) {
    if (groupe) j.moral = min(100, j.moral + 6);
    // En préparation, le stage remet en jambes ; en saison, il fatigue (surtout les anciens).
    j.forme = (j.forme + (enPrepa ? (theme == 'Physique' ? 8 : 4) : j.age >= 32 ? -24 : -16)).clamp(30, 100);
    final risque = 0.012 * (1.5 - j.robustesse / 20) * j.fragilite * (1 - c.effet(Role.preparateur) * 0.4) *
        (theme == 'Physique' ? 1.5 : groupe ? 0.5 : 1);
    if (r.nextDouble() < risque) {
      blesser(j, c, r, m);
      blesses.add(j);
    }
  }
  // 3. Le repos, jusqu'au bout des deux semaines.
  for (var k = 0; k < 2; k++) {
    if (enTreve) {
      _semaineDeTreve(m, r);
    } else if (enPrepa) {
      semainePreparation(m, r);
    } else {
      semaineSuivante(m, r);
    }
  }
  m.stageFait = true;
  if (enTreve) passerTreve(m, r); // ce qui reste de la trêve : entraînement léger
  final texte = 'Trois jours de vacances, une semaine de stage, puis du repos. Thème : ${theme.toLowerCase()}. Coût : $cout €.\n'
      '${gagnes > 0 ? 'Points de qualités gagnés par le groupe : $gagnes' : 'Pas encore de point gagné, mais des progrès en cours'}. '
      'Cohésion : ${c.cohesion} %.\n'
      '${blesses.isEmpty ? 'Aucun blessé.' : 'Blessés pendant le stage : ${blesses.map((j) => j.complet).join(', ')}.'}';
  m.message('Stage intensif : ${theme.toLowerCase()}', texte);
  return texte;
}

// ------------------------------------------------------------------ avant le match

// Prépare un match : les deux équipes, l'avantage du terrain, la fatigue du voyage.
Match preparerMatch(Monde m, int dom, int ext, Random r, {bool neutre = false}) {
  final a = campDeEquipe(m, dom), b = campDeEquipe(m, ext);
  final match = Match(a, b, r,
      bonusDomicile: neutre ? 0 : dom == m.monEquipe ? m.supporters.bonusDomicile : 0.015);
  if (!neutre) {
    final cd = m.clubs[m.equipes[dom].club], ce = m.clubs[m.equipes[ext].club];
    final km = distanceKm(cd.lat, cd.lon, ce.lat, ce.lon);
    // Les amateurs voyagent en minibus, souvent le jour même ; les pros récupèrent mieux.
    final pro = estPro(m.niveauDe(ext));
    final f = ((km - 150) / 35).clamp(0.0, 18.0) * (pro ? 0.45 : 1.0);
    if (f >= 2) {
      for (final j in b.feuille) {
        b.fatigue[j] = f;
      }
      match.avantMatch.add('Long déplacement pour ${b.nom} (${km.round()} km)'
          '${f >= 8 ? ' : les jambes sont lourdes après le voyage.' : '.'}');
    }
  }
  return match;
}

// ------------------------------------------------------------------ une semaine

// Joue la semaine : mon match (déjà joué et passé en paramètre, ou simulé ici), les autres
// matchs, puis l'entraînement, les blessures, la forme, le moral et les finances.
void semaineSuivante(Monde m, Random r, {Match? monMatch, bool dirigerCoupes = false}) {
  if (m.coupesEnAttente) avancerCoupes(m, r);
  if (m.treve > 0) passerTreve(m, r); // trêve non réglée : entraînement léger
  m.semaine++;
  final moi = m.monEquipe;
  final maPoule = m.place.containsKey(moi) ? m.pouleDe(moi) : null;
  for (final (di, pi) in m.actives) {
    final p = m.divisions[di].poules[pi];
    {
      if (m.semaine > p.journees.length) continue;
      for (final rc in p.journees[m.semaine - 1]) {
        if (rc.jouee) continue;
        if (identical(p, maPoule)) {
          final match = (rc.concerne(moi) && monMatch != null)
              ? monMatch
              : (preparerMatch(m, rc.dom, rc.ext, r)..simuler());
          rc.bd = match.scoreA;
          rc.be = match.scoreB;
          enregistrerMatch(m, match, r);
          if (rc.concerne(moi)) {
            _apresMonMatch(m, rc, moi);
            m.stageFait = false;
            final derby = estDerby(m, rc.dom, rc.ext);
            final domicile = rc.dom == moi;
            final spect = domicile
                ? min(capaciteSalle[m.monClub.palier(Inst.salle)], (spectateurs(m) * (derby ? 1.6 : 1)).round())
                : 0;
            final monCamp = domicile ? match.a : match.b;
            supportersApresMatch(m,
                domicile: domicile,
                pour: domicile ? rc.bd! : rc.be!,
                contre: domicile ? rc.be! : rc.bd!,
                derby: derby,
                spectateurs: spect,
                jeunesAlignes: monCamp.feuille.where((j) => j.age <= 21 && match.stats[j]!.minutes > 5).length,
                gestes: monCamp.feuille.fold(0, (s, j) => s + match.stats[j]!.gestes));
            _recettesMatch(m, domicile, r, derby: derby);
          }
        } else {
          final (bd, be) = Monde.scoreRapide(m.forceReelle(rc.dom), m.forceReelle(rc.ext), r);
          rc.bd = bd;
          rc.be = be;
        }
      }
    }
  }

  // Vie de mon club.
  final c = m.monClub;
  // En bas de la pyramide, l'entraînement fait davantage la différence.
  entrainer(c, r, bonus: m.niveauClub(m.moi) >= 6 ? 1.12 : 1);
  travailTactique(c, match: monMatch != null || m.monMatchDeLaSemaine() != null);
  petitesAnnonces(m, r);
  if (m.semaine == 1 && m.jeunesProposes.isNotEmpty) {
    m.message('Les jeunes non retenus', '${m.jeunesProposes.length} jeune(s) non intégré(s) restent en -18 ans ou partent.');
    m.jeunesProposes.clear();
  }
  _blessuresEtForme(m, c, r, monClub: true);
  // Les autres clubs dont l'effectif existe : forme et blessures seulement (léger).
  for (final autre in m.clubs) {
    if (autre.idx != m.moi && autre.effectif != null) _blessuresEtForme(m, autre, r);
  }
  avancerCoupes(m, r, arret: dirigerCoupes);
  conflitsDeLaSemaine(m, r);
  vieDeGroupe(m, r);
  departsDeLaSemaine(m);
  annoncerDeparts(m, r);
  avancerCellule(m, r);
  solliciterPepites(m, r);
  if (m.semaine == m.nbJournees ~/ 2) evoluerTemperaments(m, r);
  treveInternationale(m);
  offresDesAutres(m, r);
  _financesSemaine(m, r);
  _chantier(m);
  final treve = m.saisonFinie ? null : trevesDe(m).where((t) => t.apres == m.semaine).firstOrNull;
  if (treve != null) {
    m.treve = treve.semaines;
    m.stageFait = false;
    m.message(treve.nom, '${treve.semaines} semaines sans match. Depuis l\'accueil, choisis : stage intensif, entraînement léger ou repos.');
  }
  if (m.place.containsKey(m.monEquipe) && m.semaine == m.pouleDe(m.monEquipe).journees.length ~/ 2) {
    m.message('Bilan de mi-saison', 'Qui progresse, qui stagne, les conseils : le bilan est prêt, depuis l\'accueil.');
  }
  if (m.semaine == 1 || m.semaine == (m.nbJournees ~/ 2)) _versementsSponsors(m);
  if (m.semaine == m.nbJournees - 4) {
    final fins = m.effectifDe(m.moi).where((j) => j.salaire > 0 && j.finContrat <= m.saison).toList();
    if (fins.isNotEmpty) {
      m.message('Contrats qui se terminent',
          'Ces joueurs partiront en fin de saison si vous ne prolongez pas leur contrat '
          '(fiche du joueur) : ${fins.map((j) => j.complet).join(', ')}.');
    }
  }
}

void _apresMonMatch(Monde m, Rencontre rc, int moi) {
  final pour = rc.dom == moi ? rc.bd! : rc.be!;
  final contre = rc.dom == moi ? rc.be! : rc.bd!;
  final derby = estDerby(m, rc.dom, rc.ext);
  final delta = (pour > contre ? 6 : pour == contre ? 0 : -5) * (derby ? 2 : 1);
  final c = m.monClub;
  for (final j in m.effectifDe(m.moi)) {
    var d = delta.toDouble();
    if (j.infoP.pression < 0 && delta < 0) d *= 1.6;
    j.moral = (j.moral + d).round().clamp(0, 100);
  }
  // Le président juge le résultat selon la force de l'adversaire.
  final adv = rc.dom == moi ? rc.ext : rc.dom;
  final attendu = 1 / (1 + exp(-(m.forceReelle(moi) - m.forceReelle(adv)) * 0.5));
  final res = pour > contre ? 1.0 : pour == contre ? 0.5 : 0.0;
  m.confiance = (m.confiance + (res - attendu) * 4).round().clamp(0, 100);
  c.reputation = (c.reputation + (pour > contre ? 0.3 : -0.2)).round().clamp(1, 100);
}

void _blessuresEtForme(Monde m, Club c, Random r, {bool monClub = false}) {
  final eff = c.effectif!;
  final kine = c.effet(Role.kine), prep = c.effet(Role.preparateur);
  final infirmerie = c.palier(Inst.infirmerie) / 5;
  final intensite = c.intensite == Intensite.forte ? 1.5 : c.intensite == Intensite.legere ? 0.6 : 1.0;
  // Un bon capitaine (ou un leader dans le groupe) tire le moral vers le haut.
  final cap = eff.where((j) => j.id == c.capitaine).firstOrNull;
  final leaders = eff.where((j) => j.perso == Personnalite.leader).length;
  final cibleMoral = 58 + (cap == null ? 0 : cap.v(Attr.leadership) / 2) + min(2, leaders) * 2;
  for (final j in eff) {
    if (j.blessure != null) {
      j.blessure!.semaines--;
      if (j.blessure!.semaines <= 0) {
        j.blessure = null;
        j.forme = 60;
        if (monClub) m.message('Retour de blessure', '${j.complet} est de nouveau disponible.');
      }
      continue;
    }
    // Récupération de la semaine (moins si l'entraînement est intense).
    var recup = 14 + kine * 8 + infirmerie * 6 + prep * 4;
    recup += 10 * min(1.0, c.partSeance(Seance.recuperation) * 2) - 6 * c.partSeance(Seance.opposition);
    final prog = c.programmes[j.id];
    if (prog == Programme.allege) recup += 8;
    if (prog == Programme.doubleSeance) recup -= 6;
    recup -= (intensite - 1) * 10;
    j.forme = min(100, j.forme + recup.round());
    // Blessure à l'entraînement (rare).
    final risque = 0.004 * intensite * (1.5 - j.robustesse / 20) * (1 - prep * 0.4) *
        (j.forme < 50 ? 1.6 : 1) * j.fragilite *
        (prog == Programme.prevention ? 0.5 : prog == Programme.allege ? 0.7 : prog == Programme.doubleSeance ? 1.6 : 1);
    if (r.nextDouble() < risque) blesser(j, c, r, m);
    // Moral : le temps de jeu compte (selon la personnalité).
    if (monClub && m.semaine > 4 && m.treve == 0) {
      final attendu = j.note >= _noteTitulaire(eff, j.poste) - 0.5;
      final joue = j.reserve || j.matchs >= (m.semaine - 1) * 0.5;
      if (attendu && !joue) j.moral = max(0, j.moral - (3 * j.infoP.moralBanc).round());
      if (joue) j.moral = min(100, j.moral + 1);
    }
    j.moral += ((cibleMoral - j.moral) * 0.05).round();
  }
}

double _noteTitulaire(List<Joueur> eff, Poste p) {
  final l = eff.where((j) => j.poste == p).map((j) => j.note).toList()..sort();
  return l.isEmpty ? 0 : l.last;
}

// ------------------------------------------------------------------ finances

int masseSalariale(Club c) =>
    (c.effectif ?? []).fold(0, (s, j) => s + j.salaire) + c.staff.fold(0, (s, x) => s + x.salaire);

int fraisFonctionnement(int niveau) => (budgetTypique(niveau) * 0.5 / 30).round();

void _financesSemaine(Monde m, Random r) {
  final c = m.monClub;
  final niv = m.niveauClub(m.moi);
  final depenses = (masseSalariale(c) + salairesCellule(m)) * 12 / 52 + fraisFonctionnement(niv);
  c.solde -= depenses;
  if (c.solde < 0 && m.semaine % 4 == 0) {
    m.message('Trésorerie dans le rouge',
        'Le trésorier s\'inquiète : le compte du club est à ${c.solde.round()} €. '
        'Il faut réduire les salaires ou trouver de nouveaux partenaires.');
    m.confiance = max(0, m.confiance - 3);
  }
}

int spectateurs(Monde m) {
  final c = m.monClub;
  final niv = m.niveauClub(m.moi);
  final base = const {1: 4000, 2: 1800, 3: 900, 4: 500, 5: 300, 6: 180, 7: 130, 8: 100}[niv] ?? 60;
  final attrait = (0.6 + c.reputation / 100) * (1 + 0.1 * c.palier(Inst.parking)) * m.supporters.attrait;
  return min(capaciteSalle[c.palier(Inst.salle)], (base * attrait * effetPrix(m)).round());
}

int prixPlace(int niveau) => niveau <= 2 ? 15 : niveau <= 5 ? 8 : niveau <= 8 ? 5 : 3;

void _recettesMatch(Monde m, bool domicile, Random r, {bool derby = false}) {
  if (!domicile) return;
  final c = m.monClub;
  final niv = m.niveauClub(m.moi);
  final s = min(capaciteSalle[c.palier(Inst.salle)], (spectateurs(m) * (derby ? 1.6 : 1)).round());
  final recette = s * (c.prixPlace ?? prixPlace(niv)) + s * (1 + c.palier(Inst.buvette)) * 0.8;
  c.solde += recette;
}

void _versementsSponsors(Monde m) {
  final c = m.monClub;
  final total = c.sponsors.fold(0, (s, x) => s + x.montant) / 2;
  c.solde += total;
  m.message('Versement des partenaires', 'Les partenaires ont versé ${total.round()} €.');
}

void _chantier(Monde m) {
  final c = m.monClub;
  final ch = c.chantier;
  if (ch == null) return;
  if (ch.$3 <= 1) {
    c.inst[ch.$1] = ch.$2;
    c.chantier = null;
    m.message('Travaux terminés', '${nomInst[Inst.values[ch.$1]]} : palier ${ch.$2} terminé !');
  } else {
    c.chantier = (ch.$1, ch.$2, ch.$3 - 1);
  }
}

// ------------------------------------------------------------------ fin de saison

class Bilan {
  final List<String> lignes = [];
}

Bilan finDeSaison(Monde m, Random r) {
  if (m.coupesEnAttente) avancerCoupes(m, r);
  final bilan = Bilan();
  memoriserSaison(m);
  final niveauAvant = m.niveauClub(m.moi);
  // 1. Palmarès et mon classement.
  final maPoule = m.pouleDe(m.monEquipe);
  final cl = m.classement(maPoule);
  final monRang = cl.indexWhere((l) => l.equipe == m.monEquipe) + 1;
  bilan.lignes.add('${m.monClub.nom} termine ${monRang == 1 ? '1er' : '${monRang}e'} '
      'de ${m.divisionDe(m.monEquipe).nom} (${maPoule.nom}).');
  if (monRang == 1) {
    m.monClub.palmares.add('${m.saison}-${m.saison + 1} : champion de ${m.divisionDe(m.monEquipe).nom}');
  }
  noterHistorique(m);
  qualifierEurope(m, r); // d'après les classements, avant les montées et descentes
  evoluerTemperaments(m, r, fin: true);
  staffFinDeSaison(m, r);
  supportersFinDeSaison(m, monRang, cl.length, bilan.lignes);
  bilan.lignes.addAll(trophees(m));
  departsFinDeSaison(m, bilan.lignes);
  retourDesPrets(m, bilan.lignes);
  // 2. Montées et descentes.
  _monteesDescentes(m, r);
  final niveauApres = m.niveauClub(m.moi);
  carriereFinDeSaison(m, monRang, cl.length, niveauApres < niveauAvant, niveauApres > niveauAvant, r);
  if (niveauApres < niveauAvant) {
    bilan.lignes.add('MONTÉE ! La saison prochaine : ${m.divisionDe(m.monEquipe).nom}.');
    m.monClub.palmares.add('${m.saison}-${m.saison + 1} : montée en ${m.divisionDe(m.monEquipe).nom}');
    m.confiance = min(100, m.confiance + 25);
    if (estPro(niveauApres) && !estPro(niveauAvant)) {
      final ancien = m.monClub.nom;
      m.monClub.nom = nomProInvente(ancien, m.monClub.graine);
      bilan.lignes.add('Le club devient professionnel et prend un nouveau nom : ${m.monClub.nom}.');
    }
  } else if (niveauApres > niveauAvant) {
    bilan.lignes.add('Descente… La saison prochaine : ${m.divisionDe(m.monEquipe).nom}.');
    m.confiance = max(0, m.confiance - 20);
  }
  for (final j in m.libres) {
    j.age++;
  }
  // 3. Les joueurs : âge, progrès des autres clubs, retraites, contrats, jeunes.
  for (final c in m.clubs) {
    final eff = c.effectif;
    if (eff == null) continue;
    // Les petits clubs gérés par l'ordinateur s'entraînent peu et mal.
    c.seancesSemaine = nbSeances(m.niveauClub(c.idx));
    if (c.idx != m.moi) entrainer(c, r, semaines: m.niveauClub(c.idx) >= 6 ? 20 : 25);
    final niv = m.niveauClub(c.idx);
    for (final j in [...eff]) {
      j.age++;
      j.forme = 100;
      j.moral = 70;
      if (_prendSaRetraite(j, niv, r)) {
        eff.remove(j);
        _retraite(m, c, j, r, bilan);
      } else if (c.idx == m.moi && (niv >= 6 || j.salaire == 0)) {
        // Amateur : il reprend sa licence (ceux qui partent avaient prévenu, voir departs.dart).
        j.finContrat = max(j.finContrat, m.saison + 1);
      } else if (j.finContrat <= m.saison) {
        if (c.idx == m.moi) {
          eff.remove(j);
          j.emploi = false;
          m.libres.add(j);
          bilan.lignes.add('${j.complet} quitte le club (fin de contrat).');
        } else {
          j.finContrat = m.saison + 1 + r.nextInt(3);
        }
      }
      j.remiseAZeroSaison();
    }
    if (c.idx == m.moi) {
      jeunesFinDeSaison(m, r, bilan.lignes);
    } else {
      jeunesDesAutres(m, c, r);
      _renouvelerEffectif(m, c, niv, r);
    }
  }
  m.libres.removeWhere((j) => j.age > 36 || r.nextDouble() < 0.15);
  // Nouveaux joueurs libres pour garder un marché vivant.
  for (var i = 0; i < 60; i++) {
    final n = 1 + r.nextInt(12);
    final j = creerJoueur(r, ordrePostes[r.nextInt(7)], noteDuNiveau(n) - 0.5, m.saison + 1, niveauDivision: n);
    j.salaire = salaireJoueur(j, n, r);
    m.libres.add(j);
  }
  // 4. Forces des équipes lointaines : elles se rapprochent de leur nouveau niveau.
  for (var e = 0; e < m.equipes.length; e++) {
    final q = m.equipes[e];
    final cible = noteDuNiveau(m.niveauDe(e)) + m.clubs[q.club].bonusForce;
    q.force = q.force * 0.6 + cible * 0.4 + (r.nextDouble() - 0.5) * 0.8;
  }
  // 5. Budget de la nouvelle saison : subventions et partenaires (selon le niveau).
  _nouveauBudget(m, niveauApres, r, bilan);
  // 6. Nouvelle saison.
  m.saison++;
  m.semaine = 0;
  ajusterCellule(m);
  completerJeunes(m);
  m.nouveauxCalendriers(r);
  m.coupe = nouvelleCoupe(m);
  m.offres.clear();
  m.amicaux = 0;
  m.prepa = 6;
  m.treve = 0;
  m.stageFait = false;
  m.amicalCetteSemaine = false;
  m.rallongeDemandee = false;
  // Retour de vacances : la forme est à reconstruire.
  for (final j in m.effectifDe(m.moi)) {
    j.forme = 55 + Random().nextInt(15);
  }
  for (final e in m.pouleDe(m.monEquipe).equipes) {
    m.effectifDe(m.equipes[e].club);
  }
  mercatoDesAutres(m, r);
  if (m.confiance < 8) {
    m.limoge = true;
    offresApresLimogeage(m, r);
    bilan.lignes.add('Le président a perdu confiance : vous êtes remercié. '
        'D\'autres clubs vous proposent un poste (voir l\'accueil).');
  }
  m.objectif = objectifSaison(m);
  nouvelleSaisonSupporters(m, r);
  m.conflits.clear();
  m.message('Nouvelle saison ${m.saison}-${m.saison + 1}',
      '${bilan.lignes.join('\n')}\n\nObjectif fixé par le président : ${m.objectif}.');
  return bilan;
}

// Les clubs de l'ordinateur restent à leur niveau et à une taille normale : les joueurs devenus trop
// forts (ou trop faibles après une montée) changent de club et sont remplacés.
void _renouvelerEffectif(Monde m, Club c, int niv, Random r) {
  final eff = c.effectif!;
  final base = noteDuNiveau(niv) + c.bonusForce;
  bool garde(Joueur j) => m.cellule.connus.containsKey(j.id) || m.suivis.contains(j.id) || m.prets.any((p) => p.$1 == j.id);
  bool remplacable(Joueur j) => !garde(j) && j.age > 18;
  double moyenne() {
    final n = eff.map((j) => j.note).toList()..sort((a, b) => b.compareTo(a));
    return n.take(14).fold(0.0, (s, x) => s + x) / max(1, min(14, n.length));
  }

  for (var k = 0; k < 8; k++) {
    final ecart = moyenne() - (base + 0.9);
    if (ecart.abs() < 0.4) break;
    final l = eff.where(remplacable).toList()..sort((a, b) => ecart > 0 ? b.note.compareTo(a.note) : a.note.compareTo(b.note));
    if (l.isEmpty) break;
    final x = l.first;
    final j = creerJoueur(r, x.poste, base - 0.3 + r.nextDouble() * 1.2, m.saison + 1, numero: x.numero, niveauDivision: niv, pays: c.pays);
    if (niv <= 2) releverJoueur(j, base - 0.8);
    j.salaire = salaireJoueur(j, niv, r);
    eff[eff.indexOf(x)] = j;
  }
  while (eff.length > (niv <= 2 ? 20 : 18)) {
    final l = eff.where((j) => remplacable(j) && eff.where((x) => x.poste == j.poste).length > 2).toList()
      ..sort((a, b) => a.note.compareTo(b.note));
    if (l.isEmpty) break;
    eff.remove(l.first);
  }
}

bool _prendSaRetraite(Joueur j, int niveau, Random r) {
  final debut = niveau <= 2 ? 32 : niveau <= 5 ? 33 : 34;
  if (j.age < debut) return false;
  var p = 0.12 + (j.age - debut) * 0.14;
  if (j.blessure != null && j.blessure!.info.gravite == Gravite.grave) p += 0.2;
  return r.nextDouble() < p || j.age >= 41;
}

void _retraite(Monde m, Club c, Joueur j, Random r, Bilan bilan) {
  final mental = (j.v(Attr.vision) + j.v(Attr.leadership) + j.v(Attr.sangFroid)) / 3;
  final interesse = mental >= 12 ||
      j.perso == Personnalite.leader ||
      j.perso == Personnalite.professionnel ||
      j.perso == Personnalite.fidele;
  if (c.idx == m.moi) bilan.lignes.add('${j.complet} prend sa retraite à ${j.age} ans.');
  if (interesse && r.nextDouble() < 0.5) {
    final role = j.poste == Poste.gb
        ? Role.gardiens
        : j.v(Attr.endurance) + j.v(Attr.force) > 30
            ? Role.preparateur
            : Role.adjoint;
    final mb = creerMembre(r, role, m.niveauClub(c.idx), m.saison + 1, ancien: j);
    m.staffLibre.add(mb);
    if (c.idx == m.moi) {
      m.message('Un ancien veut rester au club',
          '${j.complet} aimerait devenir ${nomRole[role]!.toLowerCase()} '
          '(compétence ${texteEtoiles(etoilesStaff(mb.competence))}). Vous le trouverez dans l\'onglet Staff.');
    }
  }
}


void _nouveauBudget(Monde m, int niv, Random r, Bilan bilan) {
  final c = m.monClub;
  final subv = (budgetTypique(niv) * 0.3 * (0.85 + r.nextDouble() * 0.3)).round();
  c.solde += subv;
  bilan.lignes.add('Subventions (mairie, département, région) : $subv €.');
  c.sponsors.removeWhere((s) => s.finSaison <= m.saison);
  final cible = niv <= 2 ? 8 : niv <= 5 ? 5 : niv <= 8 ? 3 : 2;
  final bonus = c.palier(Inst.buvette);
  while (c.sponsors.length < cible + bonus ~/ 2) {
    final s = creerSponsor(r, c.ville ?? c.nom, niv, m.saison + 1);
    c.sponsors.add(s);
    bilan.lignes.add('Nouveau partenaire : ${s.nom} (${s.montant} €/saison'
        '${s.emplois > 0 ? ', ${s.emplois} emploi${s.emplois > 1 ? 's' : ''} pour des joueurs' : ''}).');
  }
  if (niv <= 8) c.solde += 25 * 150; // licences
}

// ------------------------------------------------------------------ montées et descentes

// Divisions « parentes » (au-dessus) d'une division.
int? parent(Monde m, int d) {
  final x = m.divisions[d];
  int? meilleur;
  for (var i = 0; i < m.divisions.length; i++) {
    final y = m.divisions[i];
    if (y.niveau >= x.niveau || y.pays != x.pays) continue;
    final ok = x.niveau <= 5
        ? y.niveau <= 5
        : x.comite >= 0
            ? (y.comite == x.comite || (y.comite < 0 && y.ligue == x.ligue && y.ligue >= 0))
            : (y.comite < 0 && (y.ligue == x.ligue || y.niveau <= 5));
    if (ok && (meilleur == null || y.niveau > m.divisions[meilleur].niveau)) meilleur = i;
  }
  return meilleur;
}

// Division d'accueil, en dessous, pour une équipe qui descend de la division d.
int? enfantPour(Monde m, int d, int equipe) {
  final x = m.divisions[d];
  final club = m.clubs[m.equipes[equipe].club];
  int? res;
  for (var i = 0; i < m.divisions.length; i++) {
    final y = m.divisions[i];
    if (y.niveau <= x.niveau || y.pays != x.pays) continue;
    final ok = y.niveau <= 5
        ? x.niveau <= 5
        : y.comite >= 0
            ? y.comite == club.comite && (x.comite == y.comite || x.comite < 0)
            : y.ligue == club.ligue && (x.ligue == y.ligue || x.niveau <= 5);
    if (ok && (res == null || y.niveau < m.divisions[res].niveau)) res = i;
  }
  return res;
}

bool _peutMonter(Monde m, int e, int niveauCible) {
  final q = m.equipes[e];
  if (q.numero == 1) return true;
  if (niveauCible <= 4) return false; // les réserves s'arrêtent en Nationale 3
  for (var i = 0; i < m.equipes.length; i++) {
    final o = m.equipes[i];
    if (o.club == q.club && o.numero < q.numero && m.niveauDe(i) <= niveauCible) return false;
  }
  return true;
}

void _monteesDescentes(Monde m, Random r) {
  final nd = m.divisions.length;
  final parents = [for (var d = 0; d < nd; d++) parent(m, d)];
  final montees = <int, int>{}; // équipe -> division d'arrivée
  final descentes = <int, int>{};
  // Poules non suivies : pas de matchs joués, on classe selon la force (avec du hasard).
  final classements = [
    for (var d = 0; d < m.divisions.length; d++)
      [
        for (var p = 0; p < m.divisions[d].poules.length; p++)
          m.active(d, p) ? m.classement(m.divisions[d].poules[p]) : classementVirtuel(m, m.divisions[d].poules[p], r)
      ]
  ];
  // Montées : le premier « autorisé » de chaque poule (D2 : les deux premiers ; N1 : les deux
  // meilleurs premiers de poule).
  final premiersN1 = <Ligne>[];
  for (var d = 0; d < nd; d++) {
    final par = parents[d];
    if (par == null) continue;
    final niv = m.divisions[d].niveau;
    for (final cl in classements[d]) {
      final nb = niv == 2 ? 2 : 1;
      var pris = 0;
      for (final l in cl) {
        if (pris >= nb) break;
        if (!_peutMonter(m, l.equipe, m.divisions[par].niveau)) continue;
        if (niv == 3) {
          premiersN1.add(l);
        } else {
          montees[l.equipe] = par;
        }
        pris++;
      }
    }
  }
  premiersN1.sort((a, b) => (b.pts / max(1, b.j)).compareTo(a.pts / max(1, a.j)));
  for (final l in premiersN1.take(2)) {
    montees[l.equipe] = parents[m.place[l.equipe]!.$1]!;
  }
  // Descentes, du haut vers le bas, pour garder la taille des divisions.
  final ordre = List.generate(nd, (i) => i)..sort((a, b) => m.divisions[a].niveau.compareTo(m.divisions[b].niveau));
  for (final d in ordre) {
    final div = m.divisions[d];
    final arrivent = montees.values.where((x) => x == d).length + descentes.values.where((x) => x == d).length;
    final partent = montees.entries.where((e) => m.place[e.key]!.$1 == d).length;
    var aDescendre = arrivent - partent;
    if (aDescendre <= 0) continue;
    final parPoule = (aDescendre / div.poules.length).ceil();
    for (var p = 0; p < div.poules.length && aDescendre > 0; p++) {
      final cl = classements[d][p].reversed.toList();
      var n = 0;
      for (final l in cl) {
        if (n >= parPoule || aDescendre <= 0) break;
        if (montees.containsKey(l.equipe)) continue;
        final cible = enfantPour(m, d, l.equipe);
        if (cible == null) continue; // pas de division en dessous : l'équipe reste
        descentes[l.equipe] = cible;
        n++;
        aDescendre--;
      }
    }
  }
  // Déplacements, puis redécoupage des poules (par géographie).
  final arrivees = <int, List<int>>{};
  for (final e in [...montees.entries, ...descentes.entries]) {
    final (d, p) = m.place[e.key]!;
    m.divisions[d].poules[p].equipes.remove(e.key);
    arrivees.putIfAbsent(e.value, () => []).add(e.key);
  }
  for (final e in arrivees.entries) {
    final div = m.divisions[e.key];
    final toutes = [for (final p in div.poules) ...p.equipes, ...e.value];
    _redecouper(m, div, toutes);
  }
  m.indexer();
}

void _redecouper(Monde m, Division div, List<int> equipes) {
  final k = div.poules.length;
  if (k == 1) {
    div.poules.first.equipes = equipes;
    return;
  }
  // Tri ouest -> est, puis découpage en k groupes de tailles égales.
  equipes.sort((a, b) => m.clubs[m.equipes[a].club].lon.compareTo(m.clubs[m.equipes[b].club].lon));
  final taille = (equipes.length / k).ceil();
  for (var i = 0; i < k; i++) {
    div.poules[i].equipes = equipes.skip(i * taille).take(taille).toList();
  }
  div.poules.removeWhere((p) => p.equipes.length < 2);
}

List<Ligne> classementVirtuel(Monde m, Poule p, Random r) {
  final l = [for (final e in p.equipes) (e, m.equipes[e].force + (r.nextDouble() - 0.5) * 2.5)]
    ..sort((a, b) => b.$2.compareTo(a.$2));
  final n = l.length;
  return [
    for (var i = 0; i < n; i++)
      Ligne(l[i].$1)
        ..j = 2 * (n - 1)
        ..pts = (n - i) * 3
  ];
}

// Nom d'un club qui devient pro : on garde la ville, on invente le reste.
String nomProInvente(String nom, int graine) {
  const bruit = {
    'HB', 'HBC', 'HANDBALL', 'HAND', 'CLUB', 'AS', 'US', 'ASSOCIATION', 'SPORTIVE', 'SPORTIF',
    'ES', 'CS', 'SC', 'AL', 'ENTENTE', 'UNION', 'STADE', 'OLYMPIQUE', 'RACING', 'ASPTT', 'CERCLE',
    'DE', 'DU', 'DES', 'LA', 'LE', 'LES', 'ENT.', 'ENT', 'BALL', 'AMICALE', 'LAIQUE', 'JS', 'USM',
  };
  final mots = nom.split(RegExp(r'\s+')).where((w) => !bruit.contains(w.toUpperCase())).toList();
  final ville = mots.isEmpty ? nom : mots.join(' ');
  const formes = ['Olympique {v}', 'Racing {v}', '{v} Atlas Handball', 'Élan {v}', '{v} Titans HB',
    '{v} Hand Avenir', 'Cercle {v}', '{v} Vikings', 'Avenir {v}', '{v} Lions Handball'];
  return formes[graine % formes.length].replaceAll('{v}', ville);
}
