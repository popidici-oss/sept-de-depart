// Le monde du jeu : tous les clubs de la pyramide FFHB, les divisions et leurs poules,
// la saison semaine par semaine, les montées et descentes.
//
// Astuce de légèreté : l'effectif d'un club n'est fabriqué (à partir d'une graine fixe) que
// lorsqu'on en a besoin ; seuls les effectifs « touchés » sont sauvegardés. Les clubs lointains
// ne sont représentés que par une force moyenne.
import 'dart:math';
import 'dates.dart';
import 'departs.dart';
import 'memoire.dart';
import 'joueur.dart';
import 'club.dart';
import 'extras.dart';
import 'amateurs.dart';
import 'cellule.dart';
import 'jeunes.dart';
import 'supporters.dart';
import 'europe.dart';

class Club {
  final int idx;
  String nom;
  final String? ville;
  final int ligue, comite;
  final double lat, lon;
  final int graine;
  String pays = 'FRA'; // championnat du club
  double bonusForce = 0; // grands clubs européens
  int reputation; // 0 à 100
  double solde = 0; // trésorerie (euros)
  final List<Sponsor> sponsors = [];
  final List<int> inst = List.filled(Inst.values.length, 0); // palier de chaque installation
  final List<Membre> staff = [];
  List<Joueur>? effectif; // null = pas encore fabriqué
  Tactique tactique = Tactique();
  Seance theme = Seance.equilibre;
  Intensite intensite = Intensite.normale;
  List<Seance> seances = []; // séances de la semaine (vide : seulement le thème)
  final Map<int, Programme> programmes = {}; // id du joueur -> programme individuel
  List<Seance> get semaineType => seances.isEmpty ? [theme] : seances;
  double partSeance(Seance s) => semaineType.where((x) => x == s).length / semaineType.length;
  // Part des séances que ce joueur n'aime pas.
  double partBoudee(Joueur j) => switch (j.desinteret) {
        Desinteret.defense => partSeance(Seance.defense) + partSeance(Seance.automatismesDef) + partSeance(Seance.duels),
        Desinteret.physique => partSeance(Seance.physique) + partSeance(Seance.endurance) + partSeance(Seance.musculation) + partSeance(Seance.vitesse),
        Desinteret.tactique => partSeance(Seance.tactique) + partSeance(Seance.video) + partSeance(Seance.automatismesAtt),
        Desinteret.tir => partSeance(Seance.tir) + partSeance(Seance.septMetres),
        null => 0,
      };
  final Map<int, Attr> travailIndiv = {}; // id du joueur -> caractéristique travaillée
  int? capitaine;
  // Jets de 7 m : ids dans l'ordre, avec le nombre d'échecs (tireurs) ou de buts encaissés (gardiens)
  // avant de passer au suivant ; 0 : jamais. Liste vide : le staff choisit.
  List<(int, int)> tireurs7 = [], gardiens7 = [];
  // Rotations attaque / défense : poste -> id du joueur qui défend à la place de l'attaquant.
  final Map<Poste, int> rotations = {};
  bool rotationsAuto = true; // le staff décide
  // Qui défend où : poste d'attaque -> place en défense de ce joueur (ou de celui qui défend à sa place).
  // Vide : chacun à sa place habituelle (placeNaturelle).
  final Map<Poste, PlaceDef> placesDef = {};
  bool suite7 = false; // compter seulement les échecs d'affilée
  List<int> titulaires = []; // ids choisis par l'entraîneur (sinon composition automatique)
  final Map<int, Poste> postesTitulaires = {}; // id -> poste où il est titulaire, s'il n'y joue pas d'habitude
  int seancesSemaine = 3; // selon le niveau du club ; tenu à jour par Monde.indexer
  int cohesion = 70; // 0 à 100 : les recrues doivent s'intégrer
  int? prixPlace; // null = prix conseillé
  final Map<int, int> tuteurs = {}; // id du jeune -> id de son tuteur
  final Map<Systeme, int> autoDef = {}; // maîtrise de chaque défense (0 à 100)
  final Map<Style, int> autoAtt = {}; // maîtrise de chaque style d'attaque
  // Temps de jeu partagé : poste -> (id du relais, % de temps du titulaire).
  final Map<Poste, (int, int)> partage = {};
  final Map<int, Poste> formationPoste = {}; // id du joueur -> poste qu'il apprend
  final List<String> palmares = [];
  final Memoire memoire = Memoire();
  // Construction en cours : installation, palier visé, semaines restantes.
  (int, int, int)? chantier;

  Club(this.idx, this.nom, this.ville, this.ligue, this.comite, this.lat, this.lon, this.graine,
      this.reputation);

  int palier(Inst i) => inst[i.index];
  int get emploisDisponibles => sponsors.fold(0, (s, x) => s + x.emplois);
  Membre? staffDe(Role r) {
    Membre? m;
    for (final s in staff) {
      if (s.role == r && (m == null || s.competence > m.competence)) m = s;
    }
    return m;
  }

  // Effet d'un rôle du staff : 0 (personne) à 1 (excellent).
  double effet(Role r) => (staffDe(r)?.competence ?? 0) / 20;

  Map<String, dynamic> versJson() => {
        'rep': reputation, 'solde': solde.round(),
        'sp': [for (final s in sponsors) s.versJson()],
        'inst': inst, 'staff': [for (final m in staff) m.versJson()],
        'eff': effectif == null ? null : [for (final j in effectif!) j.versJson()],
        'tac': tactique.versJson(), 'th': theme.index, 'int': intensite.index,
        'ti': travailIndiv.map((k, v) => MapEntry('$k', v.index)),
        'cap': capitaine, 't7s': [for (final x in tireurs7) [x.$1, x.$2]], 'g7s': [for (final x in gardiens7) [x.$1, x.$2]], 's7': suite7, 'tit': titulaires, 'pal': palmares,
        if (seances.isNotEmpty) 'se': [for (final s in seances) s.index],
        if (programmes.isNotEmpty) 'pi': programmes.map((k, v) => MapEntry('$k', v.index)),
        if (!rotationsAuto) 'ro': rotations.map((k, v) => MapEntry('${k.index}', v)),
        if (postesTitulaires.isNotEmpty) 'ptp': postesTitulaires.map((k, v) => MapEntry('$k', v.index)),
        if (placesDef.isNotEmpty) 'pd': placesDef.map((k, v) => MapEntry('${k.index}', v.index)),
        'coh': cohesion, 'prix': prixPlace,
        'pt': partage.map((k, v) => MapEntry('${k.index}', [v.$1, v.$2])),
        'fp': formationPoste.map((k, v) => MapEntry('$k', v.index)),
        'ad': autoDef.map((k, v) => MapEntry('${k.index}', v)), 'aa': autoAtt.map((k, v) => MapEntry('${k.index}', v)), 'tut': tuteurs.map((k, v) => MapEntry('$k', v)),
        'ch': chantier == null ? null : [chantier!.$1, chantier!.$2, chantier!.$3],
        'nom': nom,
        if (memoire.joueurs.isNotEmpty || memoire.saisons.isNotEmpty) 'mem': memoire.versJson(),
      };

  void chargerJson(Map<String, dynamic> j) {
    reputation = j['rep'];
    solde = (j['solde'] as num).toDouble();
    sponsors.addAll([for (final s in j['sp']) Sponsor.depuisJson(s)]);
    for (var i = 0; i < inst.length; i++) {
      inst[i] = j['inst'][i];
    }
    staff.addAll([for (final m in j['staff']) Membre.depuisJson(m)]);
    if (j['eff'] != null) effectif = [for (final x in j['eff']) Joueur.depuisJson(x)];
    tactique = Tactique.depuisJson(j['tac']);
    theme = Seance.values[j['th']];
    intensite = Intensite.values[j['int']];
    (j['ti'] as Map).forEach((k, v) => travailIndiv[int.parse(k)] = Attr.values[v]);
    seances = [for (final s in j['se'] ?? []) Seance.values[s]];
    ((j['pi'] ?? {}) as Map).forEach((k, v) => programmes[int.parse(k)] = Programme.values[v]);
    capitaine = j['cap'];
    tireurs7 = [for (final x in j['t7s'] ?? [if (j['t7'] != null) [j['t7'], 0]]) (x[0] as int, x[1] as int)]; // 't7' : jusqu'à la v15
    gardiens7 = [for (final x in j['g7s'] ?? []) (x[0] as int, x[1] as int)];
    suite7 = j['s7'] ?? false;
    rotationsAuto = j['ro'] == null;
    ((j['ro'] ?? {}) as Map).forEach((k, v) => rotations[Poste.values[int.parse(k)]] = v);
    ((j['ptp'] ?? {}) as Map).forEach((k, v) => postesTitulaires[int.parse(k)] = Poste.values[v]);
    ((j['pd'] ?? {}) as Map).forEach((k, v) => placesDef[Poste.values[int.parse(k)]] = PlaceDef.values[v]);
    titulaires = List<int>.from(j['tit']);
    cohesion = j['coh'] ?? 70;
    ((j['fp'] ?? {}) as Map).forEach((k, v) => formationPoste[int.parse(k)] = Poste.values[v]);
    ((j['pt'] ?? {}) as Map).forEach((k, v) => partage[Poste.values[int.parse(k)]] = (v[0] as int, v[1] as int));
    ((j['ad'] ?? {}) as Map).forEach((k, v) => autoDef[Systeme.values[int.parse(k)]] = v);
    ((j['aa'] ?? {}) as Map).forEach((k, v) => autoAtt[Style.values[int.parse(k)]] = v);
    prixPlace = j['prix'];
    ((j['tut'] ?? {}) as Map).forEach((k, v) => tuteurs[int.parse(k)] = v);
    palmares.addAll(List<String>.from(j['pal']));
    if (j['ch'] != null) chantier = (j['ch'][0], j['ch'][1], j['ch'][2]);
    nom = j['nom'] ?? nom;
    if (j['mem'] != null) memoire.charger(j['mem']);
  }
}

class EquipeJeu {
  final int club;
  final int numero; // 1 = équipe première, 2 = réserve…
  double force; // note moyenne, utilisée quand l'effectif n'est pas fabriqué
  EquipeJeu(this.club, this.numero, this.force);
}

class Rencontre {
  final int dom, ext; // indices d'équipes
  int? bd, be;
  Rencontre(this.dom, this.ext, [this.bd, this.be]);
  bool get jouee => bd != null;
  bool concerne(int e) => dom == e || ext == e;
  List versJson() => [dom, ext, bd, be];
}

class Poule {
  String nom;
  List<int> equipes;
  List<List<Rencontre>> journees = [];
  Poule(this.nom, this.equipes);
}

class Division {
  final int niveau;
  final String nom;
  final int ligue, comite;
  final List<Poule> poules;
  String pays = 'FRA';
  Division(this.niveau, this.nom, this.ligue, this.comite, this.poules);
}

class Ligne {
  final int equipe;
  int j = 0, g = 0, n = 0, p = 0, bp = 0, bc = 0, pts = 0;
  Ligne(this.equipe);
  int get diff => bp - bc;
}

class Message {
  final int saison, semaine;
  final String titre, texte;
  bool lu;
  final String? date; // absente dans les messages d'avant la version 20
  Message(this.saison, this.semaine, this.titre, this.texte, [this.lu = false, this.date]);
  List versJson() => [saison, semaine, titre, texte, lu, if (date != null) date];
}

class Monde {
  final List<String> nomsLigues, nomsComites;
  final List<Club> clubs;
  final List<EquipeJeu> equipes;
  final List<Division> divisions;
  int moi; // indice de mon club (on peut changer de club en cours de carrière)
  final int graine;
  int saison; // année de début de saison (2026 = saison 2026-2027)
  int semaine = 0; // 0 = avant-saison ; 1, 2… = journées
  int confiance = 55; // confiance du président (0 à 100)
  String objectif = '';
  int reputationCoach = 20; // ma réputation d'entraîneur (0 à 100)
  int amicaux = 0; // matchs amicaux joués cette avant-saison
  int prepa = 4; // semaines de préparation restantes avant la reprise du championnat
  bool amicalCetteSemaine = false;
  bool modeEdition = false; // crayons pour modifier joueurs et clubs (réglage du Club)
  int treve = 0; // semaines de trêve à passer avant la prochaine journée
  bool coupesEnAttente = false; // mon match de coupe de la semaine reste à jouer
  final List<Depart> departs = []; // joueurs qui pensent partir
  int toursDeparts = 0;
  bool stageFait = false; // un seul stage intensif par creux
  bool rallongeDemandee = false;
  final List<(int, int)> prets = []; // (id du joueur prêté, club d'accueil)
  final List<String> actualites = [];
  final List<int> offresEmploi = []; // clubs qui me proposent un poste
  final Set<int> suivis = {}; // joueurs de ma liste de suivi (bien connus)
  final List<PetiteAnnonce> annonces = [];
  final List<Joueur> jeunesProposes = []; // -18 ans qui peuvent monter en seniors
  Supporters supporters = Supporters();
  final List<Conflit> conflits = [];
  final List<CoupeEurope> europe = [];
  final Cellule cellule = Cellule(); // recruteurs et joueurs repérés
  final List<Joueur> jeunes18 = []; // mon équipe de -18 ans
  final Set<int> jeunesPartis = {}; // -18 ans qui ne sont plus dans l'équipe de jeunes de leur club
  int recruesJeunes = 0; // -18 ans recrutés ailleurs cette saison
  int monteesJeunes = 0; // -18 ans montés en équipe première cette saison
  final Set<int> pepites = {}; // jeunes formés au club qui ont un avenir pro
  final Set<int> proteges = {}; // pépites convaincues de rester cette saison
  final List<Sollicitation> sollicitations = [];
  bool limoge = false;
  final List<Joueur> libres = []; // joueurs sans club
  final List<Membre> staffLibre = [];
  final List<Message> messages = [];
  final List<Offre> offres = []; // offres d'autres clubs pour mes joueurs
  Coupe? coupe;
  final List<String> historique = [];
  // Position de chaque équipe : (division, poule).
  final Map<int, (int, int)> place = {};

  Monde(this.nomsLigues, this.nomsComites, this.clubs, this.equipes, this.divisions, this.moi,
      this.graine, this.saison) {
    indexer();
  }

  void indexer() {
    _actives = null;
    place.clear();
    for (var d = 0; d < divisions.length; d++) {
      for (var p = 0; p < divisions[d].poules.length; p++) {
        for (final e in divisions[d].poules[p].equipes) {
          place[e] = (d, p);
        }
      }
    }
    final niveaux = <int, int>{};
    for (final e in place.keys) {
      niveaux[equipes[e].club] = min(niveaux[equipes[e].club] ?? 13, divisionDe(e).niveau);
    }
    niveaux.forEach((c, n) => clubs[c].seancesSemaine = nbSeances(n));
  }

  Club get monClub => clubs[moi];
  int get monEquipe => equipes.indexWhere((e) => e.club == moi && e.numero == 1);
  Division divisionDe(int e) => divisions[place[e]!.$1];
  Poule pouleDe(int e) => divisions[place[e]!.$1].poules[place[e]!.$2];
  int niveauDe(int e) => place.containsKey(e) ? divisionDe(e).niveau : 13;
  int niveauClub(int c) {
    var n = 99;
    for (var i = 0; i < equipes.length; i++) {
      if (equipes[i].club == c && place.containsKey(i)) n = min(n, niveauDe(i));
    }
    return n == 99 ? 13 : n;
  }

  String nomEquipe(int e) {
    final q = equipes[e];
    return q.numero == 1 ? clubs[q.club].nom : '${clubs[q.club].nom} ${q.numero}';
  }

  String nomZone(Division d) => d.pays != 'FRA'
      ? (nations[d.pays]?.$1 ?? d.pays)
      : d.comite >= 0
      ? nomsComites[d.comite]
      : d.ligue >= 0
          ? nomsLigues[d.ligue]
          : 'National';

  // Seules les poules de mon secteur sont jouées : ma division et celles au-dessus
  // accessibles depuis mon comité et ma ligue, les poules nationales de ma région, les pros.
  Set<(int, int)>? _actives;
  Set<(int, int)> get actives => _actives ??= _calculerActives();
  bool active(int d, int p) => actives.contains((d, p));

  Set<(int, int)> _calculerActives() {
    final res = <(int, int)>{};
    final e = monEquipe;
    if (!place.containsKey(e)) return res;
    final club = monClub;
    final monNiv = divisionDe(e).niveau;
    res.add(place[e]!);
    for (var d = 0; d < divisions.length; d++) {
      final div = divisions[d];
      if (div.poules.isEmpty) continue;
      // Les élites européennes sont toujours jouées (résultats rapides) : coupes d'Europe, recrutement.
      if (div.niveau <= 2) {
        for (var p = 0; p < div.poules.length; p++) {
          res.add((d, p));
        }
        continue;
      }
      if (div.niveau >= monNiv || div.pays != club.pays) continue;
      // Les divisions au-dessus sur mon chemin : nationales, celles de ma ligue, de mon comité.
      final surMonChemin = div.niveau <= 5 ||
          (div.comite < 0 && div.ligue == club.ligue) ||
          (div.comite >= 0 && div.comite == club.comite);
      if (!surMonChemin) continue;
      // Dans chacune, la poule de mon secteur : celle dont les clubs sont les plus proches.
      var best = 0;
      var dist = double.infinity;
      for (var p = 0; p < div.poules.length; p++) {
        final eq = div.poules[p].equipes;
        if (eq.isEmpty) continue;
        final la = eq.map((x) => clubs[equipes[x].club].lat).reduce((a, b) => a + b) / eq.length;
        final lo = eq.map((x) => clubs[equipes[x].club].lon).reduce((a, b) => a + b) / eq.length;
        final dd = (la - club.lat) * (la - club.lat) + (lo - club.lon) * (lo - club.lon);
        if (dd < dist) {
          dist = dd;
          best = p;
        }
      }
      res.add((d, best));
    }
    return res;
  }

  int get nbJournees {
    var n = 0;
    for (final (d, p) in actives) {
      n = max(n, divisions[d].poules[p].journees.length);
    }
    return n;
  }
  bool get saisonFinie => semaine >= nbJournees;

  void message(String titre, String texte) {
    messages.insert(0, Message(saison, semaine, titre, texte, false, dateAnnee(dateEvenement(this))));
    if (messages.length > 250) messages.removeLast();
  }

  // ------------------------------------------------------------------ effectifs

  // Fabrique (une fois pour toutes) l'effectif d'un club.
  List<Joueur> effectifDe(int c) {
    final club = clubs[c];
    if (club.effectif != null) return club.effectif!;
    final niveau = niveauClub(c);
    final e1 = equipes.indexWhere((e) => e.club == c && e.numero == 1);
    final base = e1 >= 0 ? equipes[e1].force : noteDuNiveau(niveau);
    club.effectif = genererEffectif(Random(club.graine), base, niveau, saison, club);
    return club.effectif!;
  }

  // Note moyenne des 7 meilleurs joueurs disponibles, forme comprise.
  double forceReelle(int e) {
    final q = equipes[e];
    final eff = clubs[q.club].effectif;
    if (q.numero != 1 || eff == null) return q.force;
    final notes = <double>[];
    for (final p in ordrePostes) {
      final dispo = eff.where((j) => j.poste == p && j.disponible).toList();
      if (dispo.isEmpty) {
        notes.add(3);
        continue;
      }
      notes.add(dispo.map((j) => j.note * j.condition).reduce(max));
    }
    return notes.reduce((a, b) => a + b) / notes.length / 0.93;
  }

  // ------------------------------------------------------------------ calendrier

  static List<List<Rencontre>> calendrier(List<int> eq, Random r) {
    final l = [...eq]..shuffle(r);
    if (l.length.isOdd) l.insert(0, -1); // -1 = exempt, à la place fixe pour garder l'alternance
    final n = l.length;
    final aller = <List<Rencontre>>[];
    for (var tour = 0; tour < n - 1; tour++) {
      final j = <Rencontre>[];
      for (var i = 0; i < n ~/ 2; i++) {
        final x = l[i], y = l[n - 1 - i];
        if (x < 0 || y < 0) continue;
        // Les équipes avancent d'une place par tour : alterner selon la place alterne domicile et extérieur.
        j.add((i == 0 ? tour.isEven : i.isEven) ? Rencontre(x, y) : Rencontre(y, x));
      }
      aller.add(j);
      l.insert(1, l.removeLast());
    }
    return [
      ...aller,
      for (final j in aller) [for (final m in j) Rencontre(m.ext, m.dom)]
    ];
  }

  void nouveauxCalendriers(Random r) {
    for (final d in divisions) {
      for (final p in d.poules) {
        p.journees = calendrier(p.equipes, r);
      }
    }
  }

  List<Ligne> classement(Poule p) {
    final niveau = divisions[place[p.equipes.first]!.$1].niveau;
    final (pv, pn, pd) = points(niveau);
    final l = {for (final e in p.equipes) e: Ligne(e)};
    for (final j in p.journees) {
      for (final m in j.where((m) => m.jouee)) {
        final d = l[m.dom], x = l[m.ext];
        if (d == null || x == null) continue;
        d.j++;
        x.j++;
        d.bp += m.bd!;
        d.bc += m.be!;
        x.bp += m.be!;
        x.bc += m.bd!;
        if (m.bd! > m.be!) {
          d.g++;
          x.p++;
          d.pts += pv;
          x.pts += pd;
        } else if (m.bd! < m.be!) {
          x.g++;
          d.p++;
          x.pts += pv;
          d.pts += pd;
        } else {
          d.n++;
          x.n++;
          d.pts += pn;
          x.pts += pn;
        }
      }
    }
    final res = l.values.toList()
      ..sort((a, b) => b.pts != a.pts
          ? b.pts.compareTo(a.pts)
          : b.diff != a.diff
              ? b.diff.compareTo(a.diff)
              : b.bp.compareTo(a.bp));
    return res;
  }

  // Score rapide d'un match lointain, à partir des forces.
  static (int, int) scoreRapide(double fd, double fe, Random r) {
    double gauss() {
      final u = max(1e-9, r.nextDouble()), v = r.nextDouble();
      return sqrt(-2 * log(u)) * cos(2 * pi * v);
    }

    final ecart = (fd - fe) * 2.4 + 0.9;
    final d = (27.5 + ecart / 2 + gauss() * 3.6).round().clamp(10, 50);
    final e = (27.5 - ecart / 2 + gauss() * 3.6).round().clamp(10, 50);
    return (d, e);
  }

  Rencontre? monMatchDeLaSemaine() {
    final e = monEquipe;
    if (!place.containsKey(e)) return null;
    final p = pouleDe(e);
    if (semaine < 1 || semaine > p.journees.length) return null;
    for (final m in p.journees[semaine - 1]) {
      if (m.concerne(e)) return m;
    }
    return null; // exempt
  }
}

// ------------------------------------------------------------------ fabrication d'un effectif

const _composition = [
  Poste.gb, Poste.gb, Poste.aig, Poste.aig, Poste.arg, Poste.arg, Poste.dc, Poste.dc,
  Poste.ard, Poste.ard, Poste.aid, Poste.aid, Poste.piv, Poste.piv,
];

List<Joueur> genererEffectif(Random r, double base, int niveau, int saison, Club? club) {
  final postes = [..._composition];
  if (niveau <= 5) postes.addAll([Poste.arg, Poste.piv, Poste.def]);
  if (niveau > 5 && r.nextDouble() < 0.3) postes.add(Poste.def);
  if (niveau <= 2) postes.addAll([Poste.ard, Poste.dc]);
  final pris = <String>{};
  final numeros = <int>{};
  final vus = <Poste>{};
  final res = <Joueur>[];
  for (final p in postes) {
    final titulaire = vus.add(p);
    final niv = base + (titulaire ? 0.7 : -1.0) + (r.nextDouble() - 0.5) * 1.6;
    var num = p == Poste.gb ? (titulaire ? 1 : 12) : 2 + r.nextInt(30);
    while (!numeros.add(num)) {
      num = 2 + r.nextInt(40);
    }
    final j = creerJoueur(r, p, niv, saison, nomsPris: pris, numero: num, niveauDivision: niveau, pays: club?.pays ?? 'FRA');
    if (niveau <= 2) releverJoueur(j, base - 0.8);
    j.salaire = salaireJoueur(j, niveau, r);
    res.add(j);
  }
  return res;
}

// Chez les pros, pas de joueur très en dessous de son équipe : ses qualités utiles montent jusqu'à [mini].
void releverJoueur(Joueur j, double mini) {
  for (var k = 0; k < 12 && j.note < mini; k++) {
    for (final a in poidsPoste(j.poste).keys) {
      j.a[a.index] = min(20, j.a[a.index] + 1);
    }
  }
  j.potentiel = max(j.potentiel, j.noteEntiere);
}

int salaireJoueur(Joueur j, int niveau, Random r) {
  final n = j.note / 10;
  final base = switch (niveau) {
    // Calé pour retrouver environ 6 300 € brut par mois en moyenne en D1 (chiffre réel Starligue).
    1 => 1430.0,
    2 => 950.0,
    3 => 320.0,
    4 => 150.0,
    5 => 60.0,
    6 || 7 => 20.0,
    _ => 0.0,
  };
  return (base * pow(n, 2.5) * (0.8 + r.nextDouble() * 0.4)).round() ~/ 10 * 10;
}
