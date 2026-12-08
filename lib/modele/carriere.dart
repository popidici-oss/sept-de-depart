// Tout ce qui entoure le terrain : causeries, matchs amicaux, rapport sur l'adversaire,
// trophées, prêts, réserve, tutorat, président, carrière de l'entraîneur, mercato des autres.
import 'dart:math';
import 'joueur.dart';
import 'club.dart';
import 'monde.dart';
import 'vie.dart';
import 'cellule.dart';
import 'jeunes.dart';
import 'transferts.dart';
import '../moteur.dart' show Match, Camp;

// ------------------------------------------------------------------ causeries

enum Ton { calme, encourager, exiger, pression }

const nomTon = {
  Ton.calme: 'Rester calme et rassurer',
  Ton.encourager: 'Encourager',
  Ton.exiger: 'Exiger plus',
  Ton.pression: 'Mettre la pression',
};

// Effet d'une causerie sur chaque joueur, selon sa personnalité et le contexte.
// ecart : mon score moins celui de l'adversaire (0 avant le match).
(Map<Joueur, double>, String) causerie(Camp c, Ton ton, int ecart) {
  final res = <Joueur, double>{};
  var somme = 0.0;
  for (final j in c.feuille) {
    final p = j.perso;
    var f = switch (ton) {
      Ton.calme => p == Personnalite.fragile ? 0.03 : ecart > 4 ? -0.01 : 0.01,
      Ton.encourager => ecart < 0 ? 0.02 : 0.015,
      Ton.exiger => (p == Personnalite.bosseur || p == Personnalite.professionnel || p == Personnalite.competiteur)
          ? 0.03
          : (p == Personnalite.fragile || p == Personnalite.talentueux)
              ? -0.025
              : 0.01,
      Ton.pression => ecart >= 3
          ? -0.02 // on mène : la pression crispe
          : (p == Personnalite.competiteur || p == Personnalite.leader)
              ? 0.04
              : p == Personnalite.fragile
                  ? -0.05
                  : p == Personnalite.teteBrulee
                      ? 0.02
                      : 0.0,
    };
    res[j] = 1 + f;
    somme += f;
  }
  final moy = somme / max(1, c.feuille.length);
  final reaction = moy > 0.02
      ? 'Les joueurs sortent du vestiaire gonflés à bloc.'
      : moy > 0.005
          ? 'Le message passe bien.'
          : moy > -0.01
              ? 'Les joueurs écoutent, sans plus.'
              : 'Ça ne passe pas : certains joueurs semblent tendus.';
  return (res, reaction);
}

// ------------------------------------------------------------------ matchs amicaux

List<int> adversairesAmicaux(Monde m) {
  final c = m.monClub;
  final niv = m.niveauClub(m.moi);
  final l = <(int, double)>[];
  for (var e = 0; e < m.equipes.length; e++) {
    final q = m.equipes[e];
    if (q.numero != 1 || q.club == m.moi || !m.place.containsKey(e)) continue;
    if ((m.niveauDe(e) - niv).abs() > 2) continue;
    final o = m.clubs[q.club];
    l.add((e, distanceKm(o.lat, o.lon, c.lat, c.lon)));
  }
  l.sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final x in l.take(4)) x.$1];
}

String jouerAmical(Monde m, int adversaire, Random r) {
  final moi = m.monEquipe;
  final match = Match(campDeEquipe(m, moi), campDeEquipe(m, adversaire), r)..simuler();
  m.amicaux++;
  m.amicalCetteSemaine = true;
  final c = m.monClub;
  c.cohesion = min(100, c.cohesion + 8);
  // Un amical fatigue un peu mais remet en jambes.
  for (final j in match.a.feuille) {
    j.forme = max(60, j.forme - 6);
  }
  for (final j in match.blesses.where((j) => match.a.feuille.contains(j))) {
    blesser(j, c, r, m);
  }
  final t = 'Match amical : ${m.nomEquipe(moi)} ${match.scoreA} - ${match.scoreB} ${m.nomEquipe(adversaire)}. '
      'La cohésion du groupe progresse.';
  m.message('Match amical', t);
  return t;
}

// ------------------------------------------------------------------ rapport sur l'adversaire

String rapportAdversaire(Monde m, int adv) {
  final c = m.monClub;
  final adj = c.effet(Role.adjoint);
  final camp = campDeEquipe(m, adv);
  final terrain = camp.terrain;
  double moyZone(List<Poste> postes, double Function(Joueur) f) {
    final l = [for (final p in postes) if (terrain[p] != null) f(terrain[p]!)];
    return l.isEmpty ? 0 : l.reduce((a, b) => a + b) / l.length;
  }

  final loin = moyZone([Poste.arg, Poste.dc, Poste.ard], (j) => j.tirLoin);
  final pivot = moyZone([Poste.piv], (j) => j.tirPivot);
  final ailes = moyZone([Poste.aig, Poste.aid], (j) => j.tirAile);
  final gb = terrain[Poste.gb]?.gardien ?? 0;
  final menace = [('les arrières (tirs de loin)', loin), ('le pivot', pivot), ('les ailiers', ailes)]
    ..sort((a, b) => b.$2.compareTo(a.$2));
  final conseil = switch (menace.first.$1) {
    'le pivot' => 'une défense 6-0, bien serrée sur la ligne',
    'les ailiers' => 'une défense 6-0 ou 5-1, qui ne laisse pas d\'espace sur les côtés',
    _ => 'une défense 3-2-1 ou 4-2, qui monte sur les arrières',
  };
  final meilleur = camp.feuille.reduce((a, b) => a.note >= b.note ? a : b);
  final f = adj >= 0.5 ? 0 : adj > 0 ? 1 : 2;
  String n(double x) => f == 0 ? x.toStringAsFixed(0) : '${(x - f * 1.5).round()}-${(x + f * 1.5).round()}';
  final forme = m.place.containsKey(adv) ? m.classement(m.pouleDe(adv)).indexWhere((l) => l.equipe == adv) + 1 : 0;
  return [
    if (adj == 0) 'Tu n\'as pas d\'adjoint : ce rapport vient de ce que tu as pu observer toi-même, il est approximatif.',
    '${m.nomEquipe(adv)}${m.semaine > 0 && forme > 0 ? ', ${forme == 1 ? '1er' : '${forme}e'} du classement' : ''}.',
    'Défense habituelle : ${nomSysteme[camp.tactique.defense]}.',
    'Danger principal : ${menace.first.$1} (niveau ${n(menace.first.$2)}).',
    'Tirs de loin ${n(loin)} · pivot ${n(pivot)} · ailes ${n(ailes)} · gardien ${n(gb)}.',
    'Joueur à surveiller : ${meilleur.complet} (${nomPoste[meilleur.poste]!.toLowerCase()}).',
    'Conseil : $conseil${loin > 13 ? ', ou une défense individuelle sur ${meilleur.court}' : ''}.',
  ].join('\n');
}

// ------------------------------------------------------------------ trophées de fin de saison

List<String> trophees(Monde m) {
  final res = <String>[];
  final p = m.pouleDe(m.monEquipe);
  final joueurs = <(Joueur, Club)>[];
  for (final e in p.equipes) {
    if (m.equipes[e].numero != 1) continue;
    final c = m.clubs[m.equipes[e].club];
    for (final j in c.effectif ?? <Joueur>[]) {
      if (j.matchs >= 8) joueurs.add((j, c));
    }
  }
  if (joueurs.isEmpty) return res;
  (Joueur, Club) meilleur(bool Function(Joueur) filtre, double Function(Joueur) note) {
    final l = joueurs.where((x) => filtre(x.$1)).toList()..sort((a, b) => note(b.$1).compareTo(note(a.$1)));
    return l.isEmpty ? joueurs.first : l.first;
  }

  void prix(String titre, (Joueur, Club) x, String detail) {
    res.add('$titre : ${x.$1.complet} (${x.$2.nom}), $detail');
    if (x.$2.idx == m.moi) m.monClub.palmares.add('${m.saison}-${m.saison + 1} : $titre de la poule — ${x.$1.complet}');
  }

  final mvp = meilleur((j) => true, (j) => j.noteMoyenne);
  prix('Meilleur joueur', mvp, 'note moyenne ${mvp.$1.noteMoyenne.toStringAsFixed(1)}');
  final but = meilleur((j) => true, (j) => j.buts.toDouble());
  prix('Meilleur buteur', but, '${but.$1.buts} buts');
  final gb = meilleur((j) => j.poste == Poste.gb, (j) => j.noteMoyenne);
  if (gb.$1.poste == Poste.gb) prix('Meilleur gardien', gb, '${gb.$1.arrets} arrêts');
  final jeune = meilleur((j) => j.age <= 21, (j) => j.noteMoyenne);
  if (jeune.$1.age <= 21) prix('Meilleur jeune', jeune, '${jeune.$1.age} ans');
  final type = <String>[];
  for (final po in ordrePostes) {
    final x = meilleur((j) => j.poste == po, (j) => j.noteMoyenne);
    if (x.$1.poste == po) type.add('${abrPoste[po]} ${x.$1.court} (${x.$2.nom})');
  }
  res.add('Équipe type : ${type.join(', ')}');
  return res;
}

// ------------------------------------------------------------------ prêts

void preter(Monde m, Joueur j, int clubAccueil) {
  final c = m.monClub;
  c.effectif!.remove(j);
  c.titulaires.remove(j.id);
  final a = m.clubs[clubAccueil];
  toucher(m, a);
  a.effectif!.add(j);
  m.prets.add((j.id, clubAccueil));
  m.message('Prêt : ${j.complet}', '${j.complet} est prêté jusqu\'à la fin de la saison à ${a.nom}, '
      'où il aura du temps de jeu.');
}

List<int> clubsPourPret(Monde m) {
  final niv = m.niveauClub(m.moi);
  final c = m.monClub;
  final l = <(int, double)>[];
  for (var e = 0; e < m.equipes.length; e++) {
    final q = m.equipes[e];
    if (q.numero != 1 || q.club == m.moi || !m.place.containsKey(e)) continue;
    final n = m.niveauDe(e);
    if (n <= niv || n > niv + 3) continue;
    final o = m.clubs[q.club];
    l.add((q.club, distanceKm(o.lat, o.lon, c.lat, c.lon)));
  }
  l.sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final x in l.take(6)) x.$1];
}

void retourDesPrets(Monde m, List<String> lignes) {
  for (final (id, club) in [...m.prets]) {
    final eff = m.clubs[club].effectif;
    final j = eff?.where((x) => x.id == id).firstOrNull;
    if (j != null) {
      eff!.remove(j);
      m.monClub.effectif!.add(j);
      lignes.add('${j.complet} revient de prêt (${j.matchs} matchs, ${j.buts} buts là-bas).');
    }
  }
  m.prets.clear();
}

// ------------------------------------------------------------------ vie de groupe (chaque semaine)

void vieDeGroupe(Monde m, Random r) {
  final c = m.monClub;
  final eff = c.effectif!;
  c.cohesion = min(100, c.cohesion + 2);
  // Tutorat : le tuteur fait progresser le jeune et peut lui transmettre son état d'esprit.
  for (final e in [...c.tuteurs.entries]) {
    final jeune = eff.where((j) => j.id == e.key).firstOrNull;
    final tuteur = eff.where((j) => j.id == e.value).firstOrNull;
    if (jeune == null || tuteur == null) {
      c.tuteurs.remove(e.key);
      continue;
    }
    for (final a in [Attr.sangFroid, Attr.vision, Attr.placement, Attr.discipline]) {
      jeune.progresFins[a.index] += 0.02 * tuteur.v(a) / 15;
    }
    jeune.moral = min(100, jeune.moral + 1);
  }
  // Apprentissage d'un autre poste : plus ou moins vite selon l'apprentissage, le caractère,
  // l'adjoint… et l'envie (un joueur qui boude la défense apprend mal le poste de défenseur).
  for (final e in [...c.formationPoste.entries]) {
    final j = eff.where((x) => x.id == e.key).firstOrNull;
    if (j == null || j.poste == e.value) {
      c.formationPoste.remove(e.key);
      continue;
    }
    final envie = switch (j.perso) {
          Personnalite.bosseur || Personnalite.professionnel => 1.3,
          Personnalite.fidele || Personnalite.leader => 1.1,
          Personnalite.talentueux || Personnalite.teteBrulee => 0.75,
          Personnalite.mercenaire => 0.8,
          _ => 1.0,
        } *
        ((j.desinteret == Desinteret.defense && e.value == Poste.def) ? 0.5 : 1);
    final gain = (1.5 + j.apprentissage / 5) * envie * (0.7 + c.effet(Role.adjoint) * 0.6) * (j.age < 24 ? 1.3 : j.age > 30 ? 0.6 : 1);
    final avant = j.familiarite(e.value);
    final apres = min(100, (avant + gain).round());
    j.postesAppris[e.value] = apres;
    if (avant < 100 && apres >= 100) {
      c.formationPoste.remove(e.key);
      m.message('Nouveau poste maîtrisé', '${j.complet} maîtrise désormais le poste de ${nomPoste[e.value]!.toLowerCase()}.');
    }
  }
  // Les sorties d'équipe soudent le groupe.
  final sorties = c.semaineType.where((s) => s == Seance.cohesion).length;
  if (sorties > 0) {
    c.cohesion = min(100, c.cohesion + 2 + sorties);
    for (final j in eff) {
      j.moral = min(100, j.moral + 2);
    }
  }
  // Un joueur qui boude les séances de la semaine perd un peu le moral.
  for (final j in eff) {
    if (c.partBoudee(j) >= 0.5) j.moral = max(0, j.moral - 1);
  }
  // Prix des places : trop cher, la salle se vide un peu.
  // (l'effet est appliqué dans le calcul des spectateurs)
}

double effetPrix(Monde m) {
  final c = m.monClub;
  final conseille = prixPlace(m.niveauClub(m.moi));
  final prix = c.prixPlace ?? conseille;
  return pow(conseille / max(1, prix), 0.7).toDouble().clamp(0.3, 1.6);
}

// ------------------------------------------------------------------ président

String demanderRallonge(Monde m, Random r) {
  if (m.rallongeDemandee) return 'Le président a déjà répondu cette saison.';
  m.rallongeDemandee = true;
  final niv = m.niveauClub(m.moi);
  final chance = m.confiance / 100;
  if (r.nextDouble() < chance) {
    final montant = (budgetTypique(niv) * (0.05 + chance * 0.1)).round() ~/ 100 * 100;
    m.monClub.solde += montant;
    return 'Accordé ! Le président débloque $montant € grâce à un nouveau partenaire.';
  }
  m.confiance = max(0, m.confiance - 3);
  return 'Refusé. « Montre-moi d\'abord des résultats », répond le président.';
}

// ------------------------------------------------------------------ carrière de l'entraîneur

void carriereFinDeSaison(Monde m, int rang, int taille, bool monte, bool descend, Random r) {
  var d = 0;
  if (rang == 1) d += 8;
  if (monte) d += 6;
  if (descend) d -= 6;
  if (rang > taille * 0.75) d -= 3;
  m.reputationCoach = (m.reputationCoach + d).clamp(0, 100);
  // Offres d'emploi : des clubs d'un niveau un peu plus élevé s'intéressent à moi.
  m.offresEmploi.clear();
  final niv = m.niveauClub(m.moi);
  final cible = (niv - 1 - (m.reputationCoach ~/ 30)).clamp(1, 13);
  if (rang <= 2 || m.reputationCoach > 40) {
    final candidats = <int>[];
    for (var e = 0; e < m.equipes.length; e++) {
      final q = m.equipes[e];
      if (q.numero == 1 && q.club != m.moi && m.niveauDe(e) == cible) candidats.add(q.club);
    }
    candidats.shuffle(r);
    m.offresEmploi.addAll(candidats.take(r.nextInt(3)));
    if (m.offresEmploi.isNotEmpty) {
      m.message('Des clubs s\'intéressent à vous',
          '${m.offresEmploi.map((c) => m.clubs[c].nom).join(', ')} aimerai${m.offresEmploi.length > 1 ? 'ent' : 't'} '
          'vous confier leur équipe. Réponse depuis l\'accueil.');
    }
  }
}

// Si on est limogé : des clubs plus modestes proposent un poste.
void offresApresLimogeage(Monde m, Random r) {
  final niv = m.niveauClub(m.moi);
  final candidats = <int>[];
  for (var e = 0; e < m.equipes.length; e++) {
    final q = m.equipes[e];
    if (q.numero == 1 && q.club != m.moi && (m.niveauDe(e) - niv - 1).abs() <= 1) candidats.add(q.club);
  }
  candidats.shuffle(r);
  m.offresEmploi
    ..clear()
    ..addAll(candidats.take(4));
}

void changerDeClub(Monde m, int club) {
  final ancien = m.monClub.nom;
  m.moi = club;
  m.limoge = false;
  m.confiance = 55;
  m.offresEmploi.clear();
  m.offres.clear();
  m.prets.clear();
  m.stageFait = false;
  m.departs.clear();
  m.coupesEnAttente = false;
  m.cellule
    ..recruteurs.clear()
    ..dossiers.clear()
    ..analyste = null;
  amorcerCellule(m);
  m.jeunes18.clear();
  m.jeunesProposes.clear();
  m.sollicitations.clear();
  m.pepites.clear();
  m.proteges.clear();
  m.monteesJeunes = 0;
  completerJeunes(m);
  for (final j in m.effectifDe(club)) {
    j.saisonsCoach = 0;
  }
  for (final e in m.pouleDe(m.monEquipe).equipes) {
    m.effectifDe(m.equipes[e].club);
  }
  m.message('Nouveau club', 'Vous quittez $ancien et prenez en main ${m.monClub.nom}. Bonne chance !');
}

// ------------------------------------------------------------------ mercato des autres clubs

void mercatoDesAutres(Monde m, Random r) {
  final p = m.pouleDe(m.monEquipe);
  for (final e in p.equipes) {
    final q = m.equipes[e];
    if (q.numero != 1 || q.club == m.moi) continue;
    final c = m.clubs[q.club];
    final eff = c.effectif;
    if (eff == null || r.nextDouble() > 0.6) continue;
    // Un départ et une arrivée parmi les joueurs libres du même niveau.
    final niv = m.niveauClub(c.idx);
    final arrivants = m.libres.where((j) => (j.note - noteDuNiveau(niv)).abs() < 1.5).toList();
    if (arrivants.isEmpty) continue;
    final arrive = arrivants[r.nextInt(arrivants.length)];
    final part = (eff.where((j) => j.poste == arrive.poste).toList()..sort((a, b) => a.note.compareTo(b.note))).firstOrNull;
    m.libres.remove(arrive);
    arrive.salaire = salaireJoueur(arrive, niv, r);
    eff.add(arrive);
    if (part != null) {
      eff.remove(part);
      m.libres.add(part);
    }
    final t = '${c.nom} recrute ${arrive.complet} (${nomPoste[arrive.poste]!.toLowerCase()})'
        '${part != null ? ' et se sépare de ${part.complet}' : ''}.';
    m.actualites.insert(0, '${m.saison}-${m.saison + 1} : $t');
  }
  if (m.actualites.length > 150) m.actualites.removeRange(150, m.actualites.length);
}

// ------------------------------------------------------------------ derbys et presse

bool estDerby(Monde m, int e1, int e2) {
  final a = m.clubs[m.equipes[e1].club], b = m.clubs[m.equipes[e2].club];
  return a.idx != b.idx && distanceKm(a.lat, a.lon, b.lat, b.lon) < 25;
}

class Question {
  final String texte;
  final List<(String, int, int)> reponses; // texte, effet moral, effet confiance du président
  Question(this.texte, this.reponses);
}

// Question de journaliste après mon match (pas à chaque fois).
Question? conference(Monde m, Rencontre rc, Random r) {
  if (r.nextDouble() > 0.45) return null;
  final moi = m.monEquipe;
  final pour = rc.dom == moi ? rc.bd! : rc.be!;
  final contre = rc.dom == moi ? rc.be! : rc.bd!;
  final adv = m.nomEquipe(rc.dom == moi ? rc.ext : rc.dom);
  final derby = estDerby(m, rc.dom, rc.ext);
  if (pour > contre) {
    return Question('${derby ? 'Victoire dans le derby ! ' : ''}Votre équipe a battu $adv. Votre réaction ?', [
      ('« Bravo aux joueurs, ils ont tout donné. »', 4, 1),
      ('« C\'est bien, mais on peut faire beaucoup mieux. »', -2, 2),
      ('« Personne ne peut nous arrêter cette saison ! »', 3, -2),
    ]);
  }
  if (pour < contre) {
    return Question('${derby ? 'Le derby est perdu. ' : ''}Défaite contre $adv. Comment l\'expliquez-vous ?', [
      ('« Je prends mes responsabilités, c\'est à moi de trouver des solutions. »', 2, 1),
      ('« Certains joueurs n\'étaient pas au niveau. »', -5, 1),
      ('« L\'arbitrage nous a coûté le match. »', 1, -3),
    ]);
  }
  return Question('Match nul contre $adv. Satisfait ?', [
    ('« Un point, c\'est toujours bon à prendre. »', 1, 0),
    ('« On méritait mieux, on va travailler. »', 0, 1),
  ]);
}

void repondre(Monde m, (String, int, int) rep) {
  for (final j in m.effectifDe(m.moi)) {
    final d = rep.$2 * (j.perso == Personnalite.fragile && rep.$2 < 0 ? 2 : 1);
    j.moral = (j.moral + d).clamp(0, 100);
  }
  m.confiance = (m.confiance + rep.$3).clamp(0, 100);
}

// ------------------------------------------------------------------ sélections nationales

// Deux trêves internationales par saison : les meilleurs joueurs pros sont appelés.
void treveInternationale(Monde m) {
  final n = m.nbJournees;
  if (m.semaine != n ~/ 3 && m.semaine != (2 * n) ~/ 3) return;
  final appeles = m.effectifDe(m.moi).where((j) => j.disponible && j.note >= 15.5 && j.age >= 19).toList();
  if (appeles.isEmpty) return;
  for (final j in appeles) {
    j.moral = min(100, j.moral + 10);
    j.forme = max(40, j.forme - 12);
  }
  m.monClub.reputation = min(100, m.monClub.reputation + appeles.length);
  m.message('Trêve internationale',
      '${appeles.map((j) => j.complet).join(', ')} ${appeles.length > 1 ? 'sont appelés' : 'est appelé'} '
      'en sélection nationale. Une fierté pour le club… mais ils reviendront fatigués.');
}
