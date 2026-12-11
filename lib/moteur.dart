// Moteur du match. Les actions sont calculées une par une, au fur et à mesure :
// on peut donc changer de tactique à la mi-temps ou pendant un temps mort.
import 'dart:math';
import 'modele/joueur.dart';
import 'modele/club.dart';

export 'modele/joueur.dart';
export 'modele/club.dart'
    show Systeme, nomSysteme, aideSysteme, Style, nomStyle, Rythme, nomRythme, Tactique, SeptSix, nomSeptSix,
        Combinaison, infoCombinaison, combinaisonsJouables, PosteVide, nomPosteVide, Defense5, nomDefense5,
        PlaceDef, placeNaturelle, zonePlace, nomPlace, valeurDefense, estAvance;

// Une équipe le jour du match.
class Camp {
  final String nom;
  final int couleur;
  final List<Joueur> feuille; // joueurs inscrits sur la feuille de match
  Tactique tactique;
  // Jets de 7 m : dans l'ordre, avec le nombre d'échecs (ou de buts encaissés) avant de passer au
  // suivant (0 : jamais). Liste vide : le staff choisit.
  List<(Joueur, int)> tireurs7 = [], gardiens7 = [];
  bool suite7 = false; // compter seulement les échecs d'affilée
  final Map<Poste, Joueur> terrain = {}; // les 7 joueurs sur le terrain
  final Map<Joueur, double> fatigue = {};
  int tempsMorts = 3;
  double cohesion; // 0 à 1
  double maitriseDef, maitriseAtt; // automatismes collectifs (0 à 1)
  double poids; // importance du collectif à ce niveau
  double vivacite; // rythme du jeu à ce niveau (les pros jouent plus vite)
  // Temps de jeu partagé : poste -> (titulaire, relais, part du titulaire entre 0 et 1).
  final Map<Poste, (Joueur, Joueur, double)> partage = {};
  // Match suivi en direct : l'entraîneur décide lui-même après une blessure.
  bool manuel = false;
  final List<(Joueur, Joueur)> enAttente = []; // changements demandés, faits à la prochaine attaque placée
  final Set<Poste> imposes = {}; // changements imposés : le staff n'y touche plus
  // Rotations attaque / défense : des défenseurs entrent à chaque défense à la place d'attaquants.
  final Map<Poste, Joueur> enDefense = {}; // poste -> joueur qui défend à la place de l'attaquant
  // Qui défend où : poste d'attaque -> place en défense (vide : la place habituelle).
  final Map<Poste, PlaceDef> placesDef = {};
  PlaceDef placeDe(Poste p) => placesDef[p] ?? placeNaturelle[p] ?? PlaceDef.centreD;
  Combinaison? annoncee; // combinaison demandée pour la prochaine attaque placée
  int jaunes = 0; // avertissements de l'équipe (3 au maximum)
  // Préparation de la semaine (nombre de séances au programme, 0 à 2) : mise en place défensive,
  // répétition des combinaisons, travail des supériorités et infériorités numériques.
  double prepaDef = 0.5, prepaComb = 0.5, prepaNum = 0.5;
  Camp(this.nom, this.couleur, this.feuille, this.tactique,
      {List<Joueur>? titulaires, Map<int, Poste> postesChoisis = const {}, this.cohesion = 0.7, this.maitriseDef = 0.6,
      this.maitriseAtt = 0.6, this.poids = 0.5, this.vivacite = 1.0}) {
    for (final j in feuille) {
      fatigue[j] = 0;
    }
    // Les titulaires choisis, à leur poste ou à celui que l'entraîneur leur a donné ; le staff complète.
    final choix = <Poste, Joueur>{};
    for (final j in titulaires ?? const <Joueur>[]) {
      final p = postesChoisis[j.id] ?? j.poste;
      if (feuille.contains(j) && ordrePostes.contains(p) && !choix.containsKey(p)) choix[p] = j;
    }
    for (final p in ordrePostes) {
      final j = choix[p] ?? meilleur(p, choix.values.toSet());
      if (j != null) terrain[p] = j;
    }
    final defs = feuille.where((j) => j.poste == Poste.def && !terrain.values.contains(j)).toList()
      ..sort((x, y) => y.defense.compareTo(x.defense));
    if (defs.isNotEmpty) {
      // Il remplace en défense l'arrière ou l'ailier le moins bon défenseur.
      Poste? pire;
      var min = 99.0;
      for (final p in [Poste.arg, Poste.ard, Poste.aig, Poste.aid, Poste.piv]) {
        final j = terrain[p];
        if (j != null && j.defense < min) {
          min = j.defense;
          pire = p;
        }
      }
      if (pire != null) enDefense[pire] = defs.first;
    }
  }

  // Le meilleur joueur disponible pour un poste (même hors poste s'il le faut).
  Joueur? meilleur(Poste p, Set<Joueur> exclus) {
    Joueur? m;
    var best = -1.0;
    for (final j in feuille) {
      if (exclus.contains(j) || terrain.values.contains(j)) continue;
      final v = j.noteA(p) * j.condition * (1 - (fatigue[j] ?? 0) / 160);
      if (v > best) {
        best = v;
        m = j;
      }
    }
    return m;
  }

  Joueur get gardien => terrain[Poste.gb] ?? feuille.first;

  // Les 6 défenseurs de champ (avec les rotations prévues).
  List<Joueur> defenseursDeChamp(Set<Joueur> indisponibles) {
    final l = champ;
    enDefense.forEach((p, s) {
      final x = terrain[p];
      // Un attaquant exclu n'est pas remplacé : son équipe joue à un de moins.
      if (x == null || indisponibles.contains(x) || indisponibles.contains(s) || l.contains(s)) return;
      final i = l.indexOf(x);
      if (i >= 0) l[i] = s;
    });
    return l;
  }
  // La place de chacun des défenseurs présents : celle du poste qu'il occupe ou qu'il remplace en défense.
  Map<Joueur, PlaceDef> placesDefenseurs(List<Joueur> defs) {
    final res = <Joueur, PlaceDef>{};
    terrain.forEach((p, j) {
      if (p == Poste.gb) return;
      final s = enDefense[p];
      final qui = s != null && defs.contains(s) ? s : j;
      if (defs.contains(qui) && !res.containsKey(qui)) res[qui] = placeDe(p);
    });
    final libres = PlaceDef.values.where((x) => !res.values.contains(x)).toList();
    for (final j in defs) {
      if (!res.containsKey(j) && j != terrain[Poste.gb] && libres.isNotEmpty) res[j] = libres.removeAt(0);
    }
    return res;
  }

  List<Joueur> get champ =>
      [for (final p in ordrePostes.skip(1)) if (terrain[p] != null) terrain[p]!];
}

enum TypeAttaque { placee, contreAttaque, septMetres }

// Ce que chaque défense concède (+) ou gêne (-) face à une combinaison.
const _face = {
  Combinaison.croiseOppose: [0.04, 0.01, -0.04, -0.03],
  Combinaison.croisePivot: [-0.02, 0.0, 0.04, 0.04],
  Combinaison.ecran: [0.05, 0.0, -0.04, -0.05],
  Combinaison.rentreeAig: [-0.03, 0.03, 0.05, 0.03],
  Combinaison.rentreeAid: [-0.03, 0.03, 0.05, 0.03],
  Combinaison.rentreeDemi: [-0.03, 0.04, 0.05, 0.02],
  Combinaison.decalage: [0.0, 0.01, 0.02, -0.02],
  Combinaison.duel: [-0.03, 0.0, 0.04, 0.05],
  Combinaison.kempa: [0.02, 0.0, 0.0, 0.0],
  Combinaison.espagnole: [0.03, 0.03, 0.0, -0.02],
  Combinaison.yago: [0.04, 0.02, -0.02, -0.03],
};

// Équilibre entre les combinaisons : aucune n'est meilleure que le jeu libre dans l'absolu
// (réglé avec tool/essai_combinaisons.dart).
const equilibre = <Combinaison, double>{
  Combinaison.croiseOppose: 0.0, Combinaison.croisePivot: 0.0, Combinaison.ecran: 0.0,
  Combinaison.rentreeAig: 0.0, Combinaison.rentreeAid: 0.0, Combinaison.rentreeDemi: 0.0,
  Combinaison.decalage: -0.01, Combinaison.duel: 0.025, Combinaison.kempa: 0.0, Combinaison.espagnole: 0.0, Combinaison.yago: 0.0,
};

// Une combinaison prête à jouer : les passes, qui peut conclure (poids, zone de tir), les courses.
class Enclenchement {
  final List<Joueur> passes;
  final Map<Joueur, (double, String)> cibles;
  final Map<Joueur, (double, double)> courses; // distance au but, position sur la largeur
  Enclenchement(this.passes, this.cibles, this.courses);
  // Celui qui conclut quand la combinaison réussit : la combinaison finit toujours par son tir prévu.
  Joueur get finisseur => cibles.entries.reduce((a, b) => a.value.$1 >= b.value.$1 ? a : b).key;
}

enum Issue { but, arret, aCote, contree, perte }

class Possession {
  final int att; // 0 : équipe A attaque ; 1 : équipe B
  final TypeAttaque type;
  final Issue issue;
  final List<Joueur> passes;
  final Joueur? tireur, defenseur, exclu, blesse;
  final String zone; // d'où part le tir
  final Combinaison combinaison;
  final Map<Joueur, (double, double)> courses;
  final int debutCourses; // numéro de la passe où la combinaison démarre
  final Poste? posteBlesse; // poste à pourvoir après une blessure
  final Joueur? gardien7; // gardien entré seulement pour ce jet de 7 m
  final Set<Joueur> absents;
  final List<Joueur> terrainA, terrainB;
  final int miTemps;
  final double debut, fin;
  final int scoreA, scoreB;
  final String texte;
  final String? texteExclusion, texteBlessure, texteChangement, texteCarton;
  final List<String> commentaires; // séries, gestes, ambiance
  final bool finMiTemps, finMatch;
  Possession({
    required this.att, required this.type, required this.issue, required this.passes,
    required this.tireur, required this.defenseur, required this.exclu, required this.blesse,
    required this.absents, required this.terrainA, required this.terrainB, required this.miTemps,
    required this.debut, required this.fin, required this.scoreA, required this.scoreB,
    this.zone = 'loin', this.combinaison = Combinaison.libre, this.courses = const {}, this.debutCourses = 0,
    this.posteBlesse, this.gardien7,
    required this.texte, this.texteExclusion, this.texteBlessure, this.texteChangement,
    this.texteCarton, this.commentaires = const [],
    required this.finMiTemps, required this.finMatch,
  });
  bool get but => issue == Issue.but;
}

class Stat {
  int buts = 0, tirs = 0, arrets = 0, tirsCadresSubis = 0, exclusions = 0, pertes = 0;
  int passesD = 0; // passes décisives
  int septM = 0, septMBut = 0, interceptions = 0, contres = 0, jaunes = 0, gestes = 0;
  int septSubis = 0, septArretes = 0; // gardien
  double minutes = 0;
  // Un spécialiste des 7 m compte, même s'il n'entre que quelques secondes.
  bool get aJoue => minutes >= 1 || tirs > 0 || tirsCadresSubis > 0;
  double note(Joueur j) {
    if (minutes < 3 && tirs == 0 && tirsCadresSubis == 0) return 0;
    var n = 6.0;
    if (j.poste == Poste.gb) {
      // Très peu de temps de jeu : quelques tirs ne suffisent pas pour juger.
      final pc = tirsCadresSubis == 0 ? 0.33 : minutes < 5 ? (arrets + 3) / (tirsCadresSubis + 10) : arrets / tirsCadresSubis;
      n += (pc - 0.30) * 14 + arrets * 0.05;
    } else {
      n += buts * 0.35 - (tirs - buts) * 0.3 - pertes * 0.25 - exclusions * 0.3 +
          interceptions * 0.3 + contres * 0.3 + passesD * 0.15;
    }
    return n.clamp(3.0, 10.0);
  }
}

StatsDetail detailDuMatch(Match m, Joueur j) {
  final s = m.stats[j]!;
  return StatsDetail([
    s.aJoue ? 1 : 0, s.minutes.round(), s.buts, s.tirs, s.septM, s.septMBut, s.passesD, s.pertes,
    s.interceptions, s.contres, s.arrets, s.tirsCadresSubis, s.jaunes, s.exclusions, m.disqualifies.contains(j) ? 1 : 0,
    s.septSubis, s.septArretes,
  ]);
}

String minute(double t) => "${min(60, (t / 60).floor() + 1)}'";

const _modTir = {
  Systeme.d60: {'loin': 0.05, 'pivot': -0.08, 'aile': 0.0},
  Systeme.d51: {'loin': 0.0, 'pivot': 0.0, 'aile': 0.02},
  Systeme.d321: {'loin': -0.07, 'pivot': 0.08, 'aile': 0.05},
  Systeme.d42: {'loin': -0.09, 'pivot': 0.10, 'aile': 0.03},
};
const _modPerte = {Systeme.d60: -0.01, Systeme.d51: 0.02, Systeme.d321: 0.05, Systeme.d42: 0.06};
const _base = {'loin': 0.44, 'pivot': 0.63, 'aile': 0.53, 'ca': 0.76, 'sept': 0.72};

String zoneDe(Poste p) => switch (p) {
      Poste.arg || Poste.dc || Poste.ard => 'loin',
      Poste.piv => 'pivot',
      _ => 'aile',
    };

class Match {
  final Camp a, b;
  final Random r;
  final bool domicileA;
  final double bonusDomicile; // avantage du terrain (l'ambiance de la salle compte)
  final possessions = <Possession>[];
  final stats = <Joueur, Stat>{};
  final blesses = <Joueur>[]; // sortis sur blessure
  final Set<Joueur> serieuses = {}; // parmi eux, les blessures sérieuses
  final Set<Joueur> touches = {}; // petites blessures : ils peuvent continuer, diminués
  int scoreA = 0, scoreB = 0, miA = 0, miB = 0;
  final _exclusions = <Joueur, double>{};
  // Un exclu garde une place du terrain, vide pendant 2 minutes. [_entrants] : celui qui entrera
  // à sa place ensuite (choix de l'entraîneur, ou l'attaquant que remplaçait un spécialiste).
  final _entrants = <Joueur, Joueur>{};
  // Poste laissé vide à la place du sien : (son poste, celui qui y joue, celui qui est sorti).
  final _arranges = <Joueur, (Poste, Joueur, Joueur)>{};
  final _choisis = <Joueur>{}; // exclus dont l'entraîneur a choisi lui-même le remplaçant
  final _aPlacer = <Joueur>{}; // exclus dont il faut encore choisir le poste vide
  Joueur? entrantPour(Joueur j) => _exclusions.containsKey(j) ? _entrants[j] : null;
  bool estExclu(Joueur j) => _exclusions.containsKey(j);
  // Combinaisons jouées par chaque équipe : (essais, buts), et les dernières, que la défense lit mieux.
  final bilanCombinaisons = [<Combinaison, (int, int)>{}, <Combinaison, (int, int)>{}];
  final _dernieres = [<Combinaison>[], <Combinaison>[]];
  double _t = 0;
  int _att = 0, _mt = 1;
  bool _contre = false;
  bool _butVide = false; // l'adversaire a joué à 7 contre 6 et perdu le ballon
  final Set<Joueur> disqualifies = {};
  final _serieArrets = [0, 0], _serieStops = [0, 0], _serieButsEquipe = [0, 0], _serieButeur = [0, 0];
  final List<Joueur?> _dernierButeur = [null, null];
  final Set<Joueur> _jaunes = {};
  bool pauseMiTemps = false;
  late final Map<Joueur, double> _humeur;

  // Arbitres : certains sifflent beaucoup plus que d'autres.
  final double severite; // 0,75 (coulants) à 1,35 (très sévères)
  final String arbitres;
  final List<String> avantMatch = []; // remarques annoncées au coup d'envoi

  String get texteArbitres => 'Arbitres : M. $arbitres, ${severite >= 1.2 ? 'réputés très sévères' : severite >= 1.05 ? 'plutôt sévères' : severite <= 0.85 ? 'connus pour laisser jouer' : 'sans réputation particulière'}.';

  Match(this.a, this.b, this.r, {this.domicileA = true, this.bonusDomicile = 0.015, double? severite})
      : severite = severite ?? 0.75 + r.nextDouble() * 0.6,
        arbitres = '${noms[r.nextInt(noms.length)]} et M. ${noms[r.nextInt(noms.length)]}' {
    for (final j in [...a.feuille, ...b.feuille]) {
      stats[j] = Stat();
    }
    _humeur = {
      for (final j in [...a.feuille, ...b.feuille])
        j: 1 + (r.nextDouble() - 0.5) * 0.08 * j.infoP.regularite + j.elan
    };
  }

  Camp eq(int i) => i == 0 ? a : b;
  bool get termine => possessions.isNotEmpty && possessions.last.finMatch;
  bool get premiereJouee => _mt == 2 || termine;

  void simuler() {
    while (!termine) {
      pauseMiTemps = false;
      suivante();
    }
  }

  void reprendre() => pauseMiTemps = false;

  // Pourquoi un joueur ne peut pas entrer ni sortir (null : il peut).
  String? indisponible(Joueur j) => blesses.contains(j)
      ? 'blessé, il ne peut plus jouer.'
      : disqualifies.contains(j)
          ? 'disqualifié.'
          : _exclusions.containsKey(j)
              ? 'exclu 2 minutes.'
              : null;

  // Changement imposé par l'entraîneur : un remplacement, ou deux joueurs du terrain qui échangent
  // leurs postes. Rend le texte à annoncer, ou null si c'est impossible.
  String? changer(int camp, Joueur x, Joueur y) {
    final c = eq(camp);
    if (x == y) return null;
    if (_exclusions.containsKey(x)) return _changerExclu(c, x, y);
    if (_exclusions.containsKey(y)) return _changerExclu(c, y, x);
    if (indisponible(x) != null || indisponible(y) != null) return null;
    if ((x.poste == Poste.gb) != (y.poste == Poste.gb)) return null;
    Poste? poste(Joueur j) => c.terrain.entries.where((e) => e.value == j).firstOrNull?.key;
    final px = poste(x), py = poste(y);
    if (px == null && py == null) return null;
    if (px != null) {
      c.terrain[px] = y;
      c.imposes.add(px);
    }
    if (py != null) {
      c.terrain[py] = x;
      c.imposes.add(py);
    }
    if (px != null && py != null) return '${minute(_t)} ${x.court} et ${y.court} échangent leurs postes.';
    return px != null ? '${minute(_t)} ${y.court} remplace ${x.court}.' : '${minute(_t)} ${x.court} remplace ${y.court}.';
  }

  // Changement avec un exclu. Un joueur du banc entrera à sa place à la fin des 2 minutes (le
  // redemander annule). Un joueur du terrain prend son poste : c'est le sien qui reste vide.
  String? _changerExclu(Camp c, Joueur exclu, Joueur y) {
    if (indisponible(y) != null || y.poste == Poste.gb || exclu.poste == Poste.gb) return null;
    Poste? poste(Joueur j) => c.terrain.entries.where((e) => e.value == j).firstOrNull?.key;
    final vide = poste(exclu), py = poste(y);
    if (vide == null) return null;
    if (py == null) {
      if (_entrants[exclu] == y && !disqualifies.contains(exclu)) {
        _entrants.remove(exclu);
        _choisis.remove(exclu);
        return '${minute(_t)} ${exclu.court} reprendra lui-même sa place après son exclusion.';
      }
      _entrants.removeWhere((_, z) => z == y); // il ne peut remplacer qu'un seul exclu
      _entrants[exclu] = y;
      _choisis.add(exclu);
      return '${minute(_t)} ${y.court} entrera à la place de ${exclu.court} à la fin de l\'exclusion.';
    }
    _aPlacer.remove(exclu); // l'entraîneur a choisi lui-même le poste vide
    _arranges.remove(exclu);
    c.terrain[vide] = y;
    c.terrain[py] = exclu;
    return '${minute(_t)} ${y.court} passe ${nomPoste[vide]!.toLowerCase()} : poste vide pendant l\'exclusion, ${nomPoste[py]!.toLowerCase()}.';
  }

  // Fin des 2 minutes : la place vide est de nouveau occupée, et chacun retrouve son poste.
  void _finExclusion(Camp c, Joueur exclu) {
    final voulu = _choisis.remove(exclu) ? _entrants[exclu] : null;
    _reprendrePlace(c, exclu);
    // Choix de l'entraîneur : le staff n'y touche plus.
    for (final e in c.terrain.entries) {
      if (voulu != null && e.value == voulu) c.imposes.add(e.key);
    }
  }

  void _reprendrePlace(Camp c, Joueur exclu) {
    _aPlacer.remove(exclu);
    final voulu = _entrants.remove(exclu), arr = _arranges.remove(exclu);
    final vide = c.terrain.entries.where((e) => e.value == exclu).firstOrNull?.key;
    if (vide == null) return;
    bool libre(Joueur? j) => j != null && indisponible(j) == null && !c.terrain.values.contains(j);
    c.terrain.remove(vide);
    final entrant = libre(voulu) ? voulu : libre(exclu) ? exclu : c.meilleur(vide, {...blesses, ...disqualifies, ..._exclusions.keys});
    if (entrant == null) return;
    if (arr != null && c.terrain[arr.$1] == arr.$2 && !_exclusions.containsKey(arr.$2) && arr.$3 != entrant && (arr.$2 == arr.$3 || libre(arr.$3))) {
      c.terrain[arr.$1] = entrant;
      c.terrain[vide] = arr.$3;
      return;
    }
    c.terrain[vide] = entrant;
    // Il n'est pas à son poste : il échange avec le partenaire qui y gagne aussi.
    Poste? mieux;
    var gain = 1.0;
    for (final e in c.terrain.entries) {
      if (e.key == Poste.gb || e.key == vide || _exclusions.containsKey(e.value) || c.imposes.contains(e.key)) continue;
      final g = entrant.noteA(e.key) + e.value.noteA(vide) - entrant.noteA(vide) - e.value.noteA(e.key);
      if (g > gain) {
        gain = g;
        mieux = e.key;
      }
    }
    if (mieux != null) {
      c.terrain[vide] = c.terrain[mieux]!;
      c.terrain[mieux] = entrant;
    }
  }

  // Le poste laissé vide pendant l'exclusion : consigne de l'entraîneur, ou choix du staff. Le plus
  // souvent on remplace l'exclu poste pour poste et on se passe du pivot ou d'un ailier.
  String? _placerExclu(Camp c, Joueur exclu) {
    final p = c.terrain.entries.where((e) => e.value == exclu).firstOrNull?.key;
    if (p == null || p == Poste.gb) return null;
    final consigne = c.tactique.posteVide;
    if (consigne == PosteVide.sonPoste) return null;
    Poste? vide = posteDuVide[consigne];
    if (consigne == PosteVide.staff) {
      final aile = p == Poste.aig || p == Poste.aid;
      if (r.nextDouble() < (aile ? 0.2 : p == Poste.piv ? 0.35 : 0.1)) return null;
      final choix = [
        for (final (q, n) in [(Poste.piv, 3), (Poste.aig, 2), (Poste.aid, 2)])
          if (q != p && !c.enDefense.containsKey(q) && !c.imposes.contains(q)) for (var i = 0; i < n; i++) q
      ];
      if (choix.isEmpty) return null;
      vide = choix[r.nextInt(choix.length)];
    }
    final sort = c.terrain[vide];
    if (vide == p || sort == null || _exclusions.containsKey(sort)) return null;
    // Spécialiste défensif exclu : l'attaquant qu'il remplaçait est prêt à jouer.
    final prevu = _entrants[exclu];
    final attaquant = exclu.poste == Poste.def && !_choisis.contains(exclu) && prevu != null && indisponible(prevu) == null && !c.terrain.values.contains(prevu);
    final rempl = attaquant ? prevu : c.meilleur(p, {...blesses, ...disqualifies, ..._exclusions.keys, ...c.enDefense.values, ..._entrants.values, for (final (u, v) in c.enAttente) ...[u, v]});
    final entre = rempl != null && rempl.poste != Poste.gb && rempl.noteA(p) >= sort.noteA(p) ? rempl : sort;
    if (consigne == PosteVide.staff && entre.noteA(p) < exclu.noteA(p) * 0.7) return null;
    c.terrain[p] = entre;
    c.terrain[vide!] = exclu;
    if (attaquant && entre == prevu) {
      // Après l'exclusion, il reste à son poste et le joueur sorti revient.
      _entrants[exclu] = sort;
    } else {
      _arranges[exclu] = (p, entre, sort);
    }
    return entre == sort
        ? '${sort.court} passe ${nomPoste[p]!.toLowerCase()} pendant l\'exclusion de ${exclu.court}'
        : '${entre.court} remplace ${sort.court} pendant l\'exclusion de ${exclu.court} (sans ${nomPoste[vide]!.toLowerCase()})';
  }

  // Changement demandé en plein jeu : le match continue, il se fera au début de la prochaine attaque
  // de l'équipe, sauf contre-attaque. Redemander le même changement l'annule. Rend false si impossible.
  bool demander(int camp, Joueur x, Joueur y) {
    final c = eq(camp);
    bool bloque(Joueur j) => blesses.contains(j) || (disqualifies.contains(j) && !_exclusions.containsKey(j));
    if (x == y || bloque(x) || bloque(y) || (_exclusions.containsKey(x) && _exclusions.containsKey(y))) return false;
    if ((x.poste == Poste.gb) != (y.poste == Poste.gb)) return false;
    final postes = [for (final e in c.terrain.entries) if (e.value == x || e.value == y) e.key];
    if (postes.isEmpty) return false;
    final annule = c.enAttente.any((p) => (p.$1 == x && p.$2 == y) || (p.$1 == y && p.$2 == x));
    c.enAttente.removeWhere((p) => {p.$1, p.$2}.intersection({x, y}).isNotEmpty);
    if (annule) {
      c.imposes.removeAll(postes);
    } else {
      c.enAttente.add((x, y));
      c.imposes.addAll(postes); // d'ici là, le staff ne touche pas à ces postes
    }
    return true;
  }

  List<String> _faireChangements(int camp) {
    final c = eq(camp);
    final faits = <String>[];
    for (final p in [...c.enAttente]) {
      final (x, y) = p;
      c.enAttente.remove(p);
      final t = changer(camp, x, y);
      if (t != null) faits.add(t.substring(t.indexOf(' ') + 1).replaceAll(RegExp(r'\.$'), ''));
    }
    return faits;
  }

  // Causerie : l'entraîneur change l'état d'esprit de ses joueurs.
  void causerie(int camp, Map<Joueur, double> facteurs) {
    facteurs.forEach((j, f) => _humeur[j] = ((_humeur[j] ?? 1) * f).clamp(0.85, 1.15));
  }

  // L'entraîneur parle à un seul joueur : une fois par mi-temps. Rend sa réaction, ou null.
  final _parles = <(Joueur, int)>{};
  bool peutParler(Joueur j) => !_parles.contains((j, _mt));
  String? parler(Joueur j, Discours d) {
    if (!_parles.add((j, _mt))) return null;
    final (e, texte) = reactionDiscours(j, d, stats[j]!.note(j));
    _humeur[j] = ((_humeur[j] ?? 1) * (1 + e * 0.04)).clamp(0.85, 1.15);
    j.moral = (j.moral + e * 4).round().clamp(0, 100);
    return texte;
  }

  // Jets de 7 m : échecs du tireur ou buts encaissés par le gardien.
  final echecs7 = <Joueur, int>{};

  // Le premier de la liste qui n'a pas épuisé ses essais ; tous épuisés : celui qui a le moins échoué.
  Joueur? _designe7(List<(Joueur, int)> liste) {
    final l = liste.where((x) => indisponible(x.$1) == null).toList();
    if (l.isEmpty) return null;
    int n(Joueur j) => echecs7[j] ?? 0;
    for (final (j, limite) in l) {
      if (limite == 0 || n(j) < limite) return j;
    }
    return l.reduce((u, v) => n(v.$1) < n(u.$1) ? v : u).$1;
  }

  void _compter7(Joueur j, bool echec, bool suite) {
    if (echec) {
      echecs7[j] = (echecs7[j] ?? 0) + 1;
    } else if (suite) {
      echecs7[j] = 0;
    }
  }

  // Choix du staff : le meilleur présent, sauf si le banc a nettement mieux.
  Joueur _staff7(Camp c, List<Joueur> presents, double Function(Joueur) valeur, bool gardien) {
    Joueur max(Iterable<Joueur> l) => l.reduce((u, v) => valeur(u) >= valeur(v) ? u : v);
    final ici = max(presents);
    final banc = c.feuille.where((j) => (j.poste == Poste.gb) == gardien && indisponible(j) == null && !touches.contains(j));
    if (banc.isEmpty) return ici;
    final mieux = max(banc);
    return valeur(mieux) >= valeur(ici) + 2 ? mieux : ici;
  }

  double _k(Joueur j, int camp) {
    final fat = (eq(camp).fatigue[j] ?? 0) / 100;
    var k = j.condition * (touches.contains(j) ? 0.85 : 1) * (1 - fat * 0.4) * (_humeur[j] ?? 1) * (0.96 + 0.06 * eq(camp).cohesion);
    if (_t > 2700 && (scoreA - scoreB).abs() <= 2) k *= 1 + j.infoP.pression;
    return k;
  }

  // Calcule l'action suivante (null à la mi-temps ou à la fin).
  Possession? suivante() {
    if (termine || pauseMiTemps) return null;
    final limite = _mt == 1 ? 1800.0 : 3600.0;
    for (final j in [for (final e in _exclusions.entries) if (e.value <= _t) e.key]) {
      _exclusions.remove(j);
      _finExclusion(a.feuille.contains(j) ? a : b, j);
    }
    // Une fois le ballon récupéré ou l'attaque placée, l'équipe s'organise à un de moins.
    final arrangements = <String>[];
    if (!_contre) {
      for (final j in _aPlacer.toList()) {
        final t = _placerExclu(a.feuille.contains(j) ? a : b, j);
        if (t != null) arrangements.add(t);
      }
      _aPlacer.clear();
    }
    for (final c in [a, b]) {
      for (final e in c.terrain.entries.toList()) {
        if (disqualifies.contains(e.value) && !_exclusions.containsKey(e.value)) {
          c.terrain.remove(e.key);
          c.imposes.remove(e.key);
          final r2 = c.meilleur(e.key, {...blesses, ...disqualifies, ..._exclusions.keys});
          if (r2 != null) c.terrain[e.key] = r2;
        }
      }
    }
    final p = _action(_att, _t, _mt, _contre, limite, _contre ? const [] : [...arrangements, ..._faireChangements(_att)]);
    possessions.add(p.$1);
    _contre = p.$2;
    _t = p.$1.fin;
    _att = 1 - _att;
    if (p.$1.finMiTemps) {
      miA = scoreA;
      miB = scoreB;
      _mt = 2;
      _t = 1800;
      _att = 1;
      _contre = false;
      pauseMiTemps = true;
    }
    return p.$1;
  }

  // Fatigue et remplacements automatiques.
  String? _rotations(Camp c, double duree, Set<Joueur> absents, {required bool defend}) {
    // Qui joue vraiment : en défense, le spécialiste remplace un attaquant.
    final enJeu = {if (c.terrain[Poste.gb] != null) c.gardien, ...defend ? c.defenseursDeChamp({...absents, ...blesses, ...disqualifies}) : c.champ};
    final changements = <String>[];
    final rythme = c.tactique.rythme == Rythme.rapide
        ? 1.25
        : c.tactique.rythme == Rythme.lent
            ? 0.85
            : 1.0;
    for (final j in c.feuille) {
      final f = c.fatigue[j] ?? 0;
      if (enJeu.contains(j) && !absents.contains(j)) {
        // Les défenses avancées (3-2-1, 4-2) usent plus vite ceux qui défendent.
        final usante = defend && (c.tactique.defense == Systeme.d321 || c.tactique.defense == Systeme.d42) ? 1.15 : 1.0;
        final e = j.poste == Poste.gb ? 0.35 : (1.6 - j.v(Attr.endurance) / 20) * usante;
        c.fatigue[j] = min(100, f + duree / 60 * 2.2 * e * rythme);
        stats[j]!.minutes += duree / 60;
      } else {
        c.fatigue[j] = max(0, f - duree / 60 * 4);
      }
    }
    // Rotations programmées par l'entraîneur : le titulaire joue le début de chaque période,
    // son relais la fin (par exemple 70 % / 30 %).
    final minute = (_t % 1800) / 60;
    for (final e in c.partage.entries) {
      final p = e.key;
      if (c.imposes.contains(p)) continue;
      final (tit, dbl, part) = e.value;
      final actuel = c.terrain[p];
      if (actuel == null || absents.contains(actuel)) continue;
      final voulu = minute < part * 30 ? tit : dbl;
      final dispo = !blesses.contains(voulu) && !disqualifies.contains(voulu) && !absents.contains(voulu) &&
          !c.terrain.values.any((x) => x == voulu && x != actuel);
      if (dispo && voulu != actuel) {
        c.terrain[p] = voulu;
        changements.add('${voulu.court} remplace ${actuel.court}');
      }
    }
    final reserves = {for (final v in c.partage.values) ...[v.$1, v.$2], ...c.enDefense.values, ..._entrants.values, for (final (u, v) in c.enAttente) ...[u, v]};
    for (final p in ordrePostes) {
      if (c.partage.containsKey(p) || c.imposes.contains(p)) continue;
      final j = c.terrain[p];
      if (j == null || absents.contains(j)) continue;
      final f = c.fatigue[j] ?? 0;
      if (f < 55) continue;
      final rempl = c.meilleur(p, {...blesses, ...disqualifies, ...absents, ...reserves});
      if (rempl == null) continue;
      final gain = rempl.noteA(p) * (1 - (c.fatigue[rempl] ?? 0) / 160) - j.noteA(p) * (1 - f / 160);
      if (gain > -1.5) {
        c.terrain[p] = rempl;
        changements.add('${rempl.court} remplace ${j.court}');
      }
    }
    return changements.isEmpty ? null : changements.join(' ; ');
  }

  (Possession, bool) _action(int ia, double t, int mt, bool contre, double limite, List<String> demandes) {
    final A = eq(ia), D = eq(1 - ia);
    final rythme = A.tactique.rythme;
    final duree = contre
        ? 6 + r.nextDouble() * 5
        : (rythme == Rythme.lent ? 28 : rythme == Rythme.rapide ? 18 : 22) + r.nextDouble() * 26;
    final fin = min(t + duree / ((a.vivacite + b.vivacite) / 2), limite);
    final absents = _exclusions.keys.toSet();
    final chg = [...demandes, _rotations(A, fin - t, absents, defend: contre), _rotations(D, fin - t, absents, defend: !contre)]
        .whereType<String>()
        .join(' ; ');
    var type = contre ? TypeAttaque.contreAttaque : TypeAttaque.placee;
    // Sur une contre-attaque, personne n'a le temps de changer : les défenseurs attaquent et l'inverse.
    final hors = {...absents, ...blesses, ...disqualifies};
    final attaquants = (contre ? A.defenseursDeChamp(hors) : A.champ).where((j) => !absents.contains(j)).toList();
    final defenseurs = (contre ? D.champ : D.defenseursDeChamp(hors)).where((j) => !absents.contains(j)).toList();
    var gb = D.gardien;
    Joueur? gardien7;
    final scoreA_ = ia == 0 ? scoreA : scoreB, scoreD_ = ia == 0 ? scoreB : scoreA;
    final septSix = !contre &&
        switch (A.tactique.septSix) {
          SeptSix.jamais => false,
          SeptSix.inferiorite => attaquants.length < 6,
          SeptSix.mene => t > 3000 && scoreA_ < scoreD_,
          SeptSix.toujours => true,
        };
    final marque = D.tactique.individuelle && attaquants.isNotEmpty
        ? attaquants.reduce((u, v) => u.tirLoin >= v.tirLoin ? u : v)
        : null;
    final butVide = contre && _butVide;
    _butVide = false;
    final passes = <Joueur>[];
    Joueur? tireur, defenseur, exclu, blesse;
    Poste? posteBlesse;
    Joueur? passeur;
    String? texteExcl, texteBless, texteCarton, geste;
    final commentaires = <String>[];
    Issue issue;
    String zone;
    // Le poste occupé (pas forcément le sien) ; un spécialiste défensif garde son propre poste.
    final occupe = {for (final e in A.terrain.entries) e.value: e.key};
    Poste pj(Joueur j) => occupe[j] ?? j.poste;
    final zones = <Joueur, String>{}; // courses d'une combinaison : d'où il peut tirer
    String zj(Joueur j) => zones[j] ?? zoneDe(pj(j));
    double kA(Joueur j) => _k(j, ia) * (j == marque ? 0.85 : 1) * (pj(j) == j.poste ? 1 : 0.9 + 0.1 * j.familiarite(pj(j)) / 100);
    var combo = Combinaison.libre;
    Enclenchement? enc;
    var reussie = false, debutCourses = 0;
    (Map<String, double>, double) modDef() {
      final s = D.tactique.defense;
      if (!contre && defenseurs.length == 5) {
        final ligne = D.tactique.defense5 == Defense5.d50 || (D.tactique.defense5 == Defense5.staff && s == Systeme.d60);
        return ligne ? (_modTir[Systeme.d60]!, -0.01) : (const {'loin': -0.05, 'pivot': 0.05, 'aile': 0.04}, 0.035);
      }
      return (_modTir[s]!, _modPerte[s]!);
    }
    double kD(Joueur j) => _k(j, 1 - ia) * (j.desinteret == Desinteret.defense ? 0.94 : 1);
    double moyA(double Function(Joueur) f) =>
        attaquants.fold(0.0, (s, j) => s + f(j) * kA(j)) / max(1, attaquants.length);
    double moyD(double Function(Joueur) f) =>
        defenseurs.fold(0.0, (s, j) => s + f(j) * kD(j)) / max(1, defenseurs.length);
    // La défense face à un tir : ceux qui gardent la zone du tir comptent double.
    // Chacun vaut ce que vaut un joueur à sa place dans ce système (qualités, taille, poids).
    final placesD = D.placesDefenseurs(defenseurs);
    double vaut(Joueur j) => valeurDefense(j, placesD[j] ?? PlaceDef.centreD, D.tactique.defense);
    double defZone(String z) {
      var s = 0.0, t = 0.0;
      for (final j in defenseurs) {
        final zp = zonePlace[placesD[j]];
        final w = zp == z ? 2.0 : z == 'loin' && zp == 'pivot' ? 1.5 : 1.0;
        s += vaut(j) * kD(j) * w;
        t += w;
      }
      return t == 0 ? 0 : s / t;
    }

    // Jeu avec le pivot : celui des arrières qui le servent et celui du pivot lui-même.
    final arr = attaquants.where((j) => baseArriere.contains(pj(j))).toList();
    final pivotA = attaquants.where((j) => pj(j) == Poste.piv).firstOrNull;
    final jeuPivot = (arr.isEmpty ? 10.0 : arr.fold(0.0, (t, j) => t + j.v(Attr.jeuPivot) * kA(j)) / arr.length) * 0.6 +
        (pivotA == null ? 10.0 : pivotA.v(Attr.jeuPivot) * kA(pivotA)) * 0.4;

    // Le système convient-il aux défenseurs ? Positif : leurs qualités collent à leurs places.
    final adequation = defenseurs.isEmpty ? 0.0 : defenseurs.fold(0.0, (s, j) => s + vaut(j) - j.defense) / defenseurs.length;

    Joueur auHasard(List<Joueur> l, double Function(Joueur) poids) {
      final total = l.fold<double>(0, (s, j) => s + max(0.01, poids(j)));
      var x = r.nextDouble() * total;
      for (final j in l) {
        x -= max(0.01, poids(j));
        if (x <= 0) return j;
      }
      return l.last;
    }

    if (type == TypeAttaque.contreAttaque) {
      tireur = auHasard(attaquants, (j) {
        final aile = j.poste == Poste.aig || j.poste == Poste.aid;
        return pow(j.v(Attr.vitesse) * kA(j), 2) * (aile ? 3 : 1).toDouble();
      });
      passes.add(tireur);
      zone = 'ca';
      if (r.nextDouble() < 0.08) {
        issue = Issue.perte;
        defenseur = auHasard(defenseurs, (j) => j.v(Attr.vitesse).toDouble());
        stats[tireur]!.pertes++;
      } else {
        issue = Issue.but;
      }
    } else {
      final arrieres = attaquants
          .where((j) => pj(j) == Poste.arg || pj(j) == Poste.dc || pj(j) == Poste.ard)
          .toList();
      final circuit = arrieres.isNotEmpty ? arrieres : attaquants;
      Joueur porteur =
          circuit.firstWhere((j) => pj(j) == Poste.dc, orElse: () => circuit.first);
      passes.add(porteur);
      final nb = 2 + r.nextInt(4);
      for (var i = 0; i < nb; i++) {
        final choix =
            (r.nextDouble() < 0.15 ? attaquants : circuit).where((j) => j != porteur).toList();
        if (choix.isEmpty) break;
        porteur = choix[r.nextInt(choix.length)];
        passes.add(porteur);
      }
      final agressif = D.tactique.defense == Systeme.d42 || D.tactique.defense == Systeme.d321;
      // Avertissement (carton jaune) : un par joueur, trois au plus par équipe, jamais après une exclusion.
      if (D.jaunes < 3 && r.nextDouble() < 0.045 * severite) {
        final candidats = defenseurs.where((j) => !_jaunes.contains(j) && stats[j]!.exclusions == 0).toList();
        if (candidats.isNotEmpty) {
          final j = auHasard(candidats, (x) => (24.0 - x.v(Attr.discipline)) * (1 + x.infoP.discipline));
          _jaunes.add(j);
          D.jaunes++;
          stats[j]!.jaunes++;
          texteCarton = '${minute(t + duree * 0.2)} Carton jaune pour ${j.court} (${D.nom}) : ${_hasard(const ['faute sur le tireur', 'ceinturage', 'contestation', 'retenue de maillot', 'charge en défense'])}.';
        }
      }
      if (r.nextDouble() < (agressif ? 0.068 : 0.058) * severite && defenseurs.length > 4) {
        exclu = auHasard(
            defenseurs,
            (j) =>
                (24.0 - j.v(Attr.discipline)) * (1 + j.infoP.discipline) +
                j.v(Attr.combativite) * 0.3);
        defenseurs.remove(exclu);
        _exclusions[exclu] = t + duree * 0.4 + 120;
        stats[exclu]!.exclusions++;
        texteExcl = "${minute(t + duree * 0.4)} Exclusion 2 min : ${exclu.court} (${D.nom})";
        if (stats[exclu]!.exclusions >= 3) {
          disqualifies.add(exclu);
          texteExcl = '$texteExcl — troisième exclusion : carton rouge, il est disqualifié !';
        } else if (r.nextDouble() < 0.02) {
          // Faute grossière : disqualification directe. L'équipe joue aussi 2 minutes à un de moins.
          disqualifies.add(exclu);
          texteExcl = '${minute(t + duree * 0.4)} CARTON ROUGE direct pour ${exclu.court} (${D.nom}) : '
              '${_hasard(const ['faute dangereuse sur un joueur en suspension', 'coup au visage', 'poussette dans le dos en pleine course'])}. Son équipe joue 2 minutes à un de moins.';
        }
        final place = D.enDefense.entries.where((e) => e.value == exclu).firstOrNull?.key, sorti = D.terrain[place];
        if (!D.terrain.values.contains(exclu) && place != null && sorti != null) {
          D.terrain[place] = exclu;
          _entrants[exclu] = sorti;
        }
        _aPlacer.add(exclu);
      }
      final ecart = attaquants.length + (septSix ? 1 : 0) - defenseurs.length;
      final (mTir, mPerte) = modDef();
      // La combinaison : annoncée par l'entraîneur, prévue pour la situation, ou tirée du répertoire.
      combo = _choisirCombinaison(A, D, ia, ecart);
      if (combo != Combinaison.libre) {
        enc = _enclencher(combo, {for (final j in attaquants) pj(j): j});
        if (enc == null) combo = Combinaison.libre;
      }
      var bonusPerte = 0.0;
      if (enc != null) {
        if (passes.length > 3) passes.removeRange(3, passes.length);
        debutCourses = passes.length;
        for (final j in enc.passes) {
          if (passes.last != j) passes.add(j);
        }
        enc.cibles.forEach((j, c) => zones[j] = c.$2);
        final meneurs = enc.passes;
        final jeu = meneurs.fold(0.0, (s, j) => s + (combo == Combinaison.duel ? j.v(Attr.feinte) : j.jeuPasse) * kA(j)) / meneurs.length;
        final lecture = moyD((j) => (combo == Combinaison.duel ? j.v(Attr.def1c1) : j.v(Attr.placement)).toDouble());
        final deja = _dernieres[ia].where((c) => c == combo).length;
        final pr = 0.62 + A.prepaComb * 0.07 + (combo == Combinaison.croisePivot || combo == Combinaison.ecran || combo == Combinaison.yago ? (jeuPivot - 10) * 0.012 : 0) + (jeu - lecture) * 0.025 + (A.maitriseAtt - 0.6) * 0.4 - max(0, deja - 2) * 0.07 - (combo == Combinaison.kempa ? 0.12 : 0);
        reussie = r.nextDouble() < pr.clamp(0.15, 0.92);
        bonusPerte = reussie ? -0.015 : combo == Combinaison.kempa ? 0.10 : 0.04;
      }
      _dernieres[ia].add(combo);
      if (_dernieres[ia].length > 10) _dernieres[ia].removeAt(0);
      final pPerte = 0.10 + bonusPerte +
          (moyD((j) => j.v(Attr.interception) * 0.5 + j.defense * 0.5) - moyA((j) => j.jeuPasse)) *
              0.008 +
          mPerte -
          (A.maitriseAtt - 0.5) * 0.05 * A.poids +
          (D.maitriseDef - 0.5) * 0.04 * D.poids +
          adequation * 0.025 +
          (rythme == Rythme.rapide ? 0.025 : rythme == Rythme.lent ? -0.02 : 0) -
          ecart * 0.02;
      final pSept = 0.075 + (exclu != null ? 0.3 : 0);
      final x = r.nextDouble();
      if (x < pPerte) {
        issue = Issue.perte;
        tireur = passes.last;
        defenseur = auHasard(defenseurs, (j) => j.v(Attr.interception) * kD(j));
        stats[tireur]!.pertes++;
        stats[defenseur]!.interceptions++;
        zone = 'loin';
      } else if (x < pPerte + pSept) {
        type = TypeAttaque.septMetres;
        // Le temps est arrêté : un tireur et un gardien peuvent entrer juste pour ce jet.
        tireur = _designe7(A.tireurs7) ?? _staff7(A, attaquants, (j) => j.tir7m, false);
        if (!attaquants.contains(tireur)) stats[tireur]!.minutes += 0.1;
        final g = _designe7(D.gardiens7) ?? _staff7(D, [gb], (j) => j.gardienFace, true);
        if (g != gb) {
          gb = gardien7 = g;
          stats[g]!.minutes += 0.1;
        }
        zone = 'sept';
        issue = Issue.but;
      } else {
        final st = A.tactique.style;
        // Combinaison réussie : le tir prévu (un décalage finit à l'aile). Lue par la défense : celui qui
        // a le ballon à la fin de la combinaison doit forcer son tir.
        tireur = enc != null ? (reussie ? enc.finisseur : enc.passes.last) : auHasard(attaquants, (j) {
          var p = switch (pj(j)) {
            Poste.arg || Poste.ard => 0.19,
            Poste.dc => 0.15,
            Poste.piv => 0.18,
            _ => 0.145,
          };
          final z = zj(j);
          if (st == Style.loin && z == 'loin') p *= 1.35;
          if (st == Style.pivot && z == 'pivot') p *= 1.6;
          if (st == Style.ailes && z == 'aile') p *= 1.6;
          final zm = mTir[z]!;
          final val = z == 'loin' ? j.tirLoin : z == 'pivot' ? j.tirPivot : j.tirAile;
          // Le pivot ne reçoit des ballons que si ses arrières savent le trouver (et lui se démarquer).
          if (z == 'pivot') p *= 0.6 + jeuPivot / 25;
          return p * (val * kA(j) / 12) * (1 + zm * 3) * (j == marque ? 0.6 : 1);
        });
        if (passes.last != tireur) passes.add(tireur);
        zone = zj(tireur);
        issue = Issue.but;
      }
    }

    if (issue != Issue.perte) {
      final ecart = attaquants.length + (septSix ? 1 : 0) - defenseurs.length;
      final placee = zone == 'loin' || zone == 'pivot' || zone == 'aile';
      final valTir = switch (zone) {
        'loin' => tireur.tirLoin,
        'pivot' => tireur.tirPivot,
        'aile' => tireur.tirAile,
        'ca' => tireur.tirContre,
        _ => tireur.tir7m,
      };
      final valGb = (zone == 'loin' ? gb.gardien : gb.gardienFace) * kD(gb);
      var p = (butVide ? 0.9 : _base[zone]!) +
          (placee ? modDef().$1[zone]! * 1.4 : 0) +
          (placee ? (A.maitriseAtt - 0.5) * 0.06 * A.poids - (D.maitriseDef - 0.5) * 0.06 * D.poids : 0) +
          (valTir * kA(tireur) - valGb) * 0.016 +
          (placee ? (moyA((j) => j.jeuPasse) - defZone(zone)) * 0.02 : 0) +
          ecart * 0.07 +
          (placee ? -D.prepaDef * 0.02 - adequation * 0.07 : 0) +
          (zone == 'pivot' ? (jeuPivot - 10) * 0.006 : 0) +
          (ecart > 0 ? A.prepaNum * 0.03 : ecart < 0 ? -D.prepaNum * 0.03 : 0) +
          ((ia == 0) == domicileA ? bonusDomicile : 0) +
          (marque != null && tireur != marque ? 0.015 : 0) +
          (placee && enc != null ? (reussie ? 0.05 + _face[combo]![D.tactique.defense.index] * 1.5 : -0.04) + equilibre[combo]! : 0);
      if (butVide) p += 0.3;
      // Gestes techniques : roucoulette, lob, chabala. Tentés par les joueurs créatifs,
      // réussis grâce à la technique, à la finition et au sang-froid.
      final creat = tireur.v(Attr.creativite);
      final chanceGeste = (0.015 + max(0, creat - 8) * 0.007) *
          switch (zone) { 'aile' => 1.6, 'ca' => 1.8, 'sept' => 0.6, 'loin' => 0.4, _ => 0.5 };
      if (!butVide && r.nextDouble() < chanceGeste) {
        geste = switch (zone) {
          'aile' => r.nextBool() ? 'roucoulette' : 'lob',
          'ca' => 'chabala',
          'pivot' => 'roucoulette',
          _ => 'lob',
        };
        final talent = (creat + tireur.v(Attr.precision) + tireur.v(Attr.feinte) + tireur.v(Attr.sangFroid)) / 4;
        p = 0.5 + (talent * kA(tireur) - valGb) * 0.035;
        stats[tireur]!.gestes++;
      }
      p = p.clamp(0.12, 0.95);
      final st = stats[tireur]!;
      st.tirs++;
      if (zone == 'sept') st.septM++;
      if (r.nextDouble() < p) {
        issue = Issue.but;
        st.buts++;
        if (zone == 'sept') st.septMBut++;
        // Passe décisive : le dernier passeur ; en contre-attaque, souvent la relance du gardien.
        if (zone == 'ca' && r.nextDouble() < 0.7) {
          final partenaires = attaquants.where((j) => j != tireur).toList();
          passeur = r.nextDouble() < 0.45 || partenaires.isEmpty ? A.gardien : auHasard(partenaires, (j) => j.jeuPasse);
        } else if (zone != 'ca' && zone != 'sept' && passes.length >= 2) {
          final p = passes[passes.length - 2];
          if (p != tireur && r.nextDouble() < (zone == 'loin' ? 0.45 : 0.8)) passeur = p;
        }
        if (passeur != null) stats[passeur]!.passesD++;
        stats[gb]!.tirsCadresSubis++;
        if (ia == 0) {
          scoreA++;
        } else {
          scoreB++;
        }
      } else {
        final y = r.nextDouble();
        final contreur = zone == 'loin' && defenseurs.isNotEmpty
            ? auHasard(defenseurs, (j) => (j.v(Attr.contre) + j.v(Attr.detente)) * kD(j))
            : null;
        final pContre = contreur == null ? 0.0 : 0.12 + (contreur.v(Attr.contre) - 10) * 0.012;
        if (contreur != null && y < pContre) {
          issue = Issue.contree;
          defenseur = contreur;
          stats[contreur]!.contres++;
        } else if (y < pContre + 0.28) {
          issue = Issue.aCote;
        } else {
          issue = Issue.arret;
          stats[gb]!.arrets++;
          stats[gb]!.tirsCadresSubis++;
        }
      }
    }

    if (type == TypeAttaque.septMetres) {
      _compter7(tireur, issue != Issue.but, A.suite7);
      _compter7(gb, issue == Issue.but, D.suite7);
      if (issue != Issue.aCote) stats[gb]!.septSubis++;
      if (issue == Issue.arret) stats[gb]!.septArretes++;
    }

    // Blessure (rare) : le joueur sort, un remplaçant entre.
    for (final camp in [A, D]) {
      for (final j in camp.terrain.values.toList()) {
        if (blesse != null) break;
        if (_exclusions.containsKey(j)) continue; // il est sur le banc
        final risque = 0.00016 *
            (1.45 - j.robustesse / 20) *
            (1 + (camp.fatigue[j] ?? 0) / 100) *
            (j.perso == Personnalite.professionnel ? 0.8 : 1) *
            j.fragilite *
            (touches.contains(j) ? 25 : 1); // jouer blessé, c'est risquer l'aggravation
        if (r.nextDouble() < risque) {
          blesse = j;
          final serieuse = touches.contains(j) || r.nextDouble() < 0.3;
          if (!serieuse && camp.manuel) {
            touches.add(j);
            texteBless = '${minute(fin)} ${j.court} (${camp.nom}) est touché mais peut continuer, diminué. À toi de voir s\'il reste.';
            break;
          }
          touches.remove(j);
          blesses.add(j);
          if (serieuse) serieuses.add(j);
          final p = camp.terrain.entries.firstWhere((e) => e.value == j).key;
          camp.terrain.remove(p);
          camp.imposes.remove(p);
          posteBlesse = p;
          final rempl = camp.meilleur(p, {...blesses, ...disqualifies, ...absents});
          if (rempl != null) camp.terrain[p] = rempl;
          texteBless = '${minute(fin)} ${j.court} (${camp.nom}) se blesse${serieuse ? ' gravement' : ''} et doit sortir'
              '${rempl != null ? ' ; ${rempl.court} le remplace' : ''}';
        }
      }
    }

    if (enc != null) {
      final (n, b) = bilanCombinaisons[ia][combo] ?? (0, 0);
      bilanCombinaisons[ia][combo] = (n + 1, b + (issue == Issue.but ? 1 : 0));
    }
    final tc = tireur.court;
    final m = minute(fin);
    final sur = passeur == null ? '' : ', passe de ${passeur.court}';
    // Le commentaire suit la combinaison montrée par l'animation : réussie, elle finit par son tir prévu ;
    // lue par la défense, le dernier porteur force son tir.
    final masc = const {Combinaison.croiseOppose, Combinaison.croisePivot, Combinaison.ecran, Combinaison.decalage, Combinaison.duel, Combinaison.kempa, Combinaison.yago};
    final bienJoue = '${infoCombinaison[combo]!.$1} bien joué${masc.contains(combo) ? '' : 'e'}';
    final lue = enc != null && !reussie && type == TypeAttaque.placee
        ? const {
            Combinaison.croiseOppose: 'le croisé', Combinaison.croisePivot: 'le croisé côté pivot', Combinaison.ecran: 'l\'écran',
            Combinaison.rentreeAig: 'la rentrée de l\'ailier', Combinaison.rentreeAid: 'la rentrée de l\'ailier',
            Combinaison.rentreeDemi: 'la rentrée du demi-centre', Combinaison.decalage: 'le décalage', Combinaison.duel: 'le duel',
            Combinaison.kempa: 'la kempa',
            Combinaison.espagnole: 'l\'espagnole', Combinaison.yago: 'le yago',
          }[combo]
        : null;
    final passif = issue == Issue.perte && type == TypeAttaque.placee && rythme == Rythme.lent && r.nextDouble() < 0.35;
    final texte = passif
        ? '$m Jeu passif sifflé contre ${A.nom}'
        : geste != null
        ? '$m ${_texteGeste(geste, tc, gb.court, issue == Issue.but, type == TypeAttaque.septMetres)}'
        : butVide && issue == Issue.but
        ? '$m But de $tc dans le but vide !'
        : switch ((type, issue)) {
      (TypeAttaque.septMetres, Issue.but) => '$m Jet de 7 m transformé par $tc',
      (TypeAttaque.septMetres, Issue.arret) => '$m Jet de 7 m de $tc arrêté par ${gb.court} !',
      (TypeAttaque.septMetres, _) => '$m Jet de 7 m de $tc sur le poteau',
      (TypeAttaque.contreAttaque, Issue.but) => '$m But en contre-attaque de $tc$sur',
      (_, Issue.but) => '$m But de $tc (${abrPoste[pj(tireur)]})$sur${reussie ? '. $bienJoue !' : lue != null ? ', malgré la défense qui avait lu $lue' : ''}',
      (_, Issue.arret) => reussie ? '$m $bienJoue, mais ${gb.court} arrête le tir de $tc' : '$m ${lue != null ? '${D.nom} a lu $lue : $tc force et ' : 'Arrêt de '}${lue != null ? '${gb.court} arrête' : '${gb.court} devant $tc'}',
      (_, Issue.aCote) => reussie ? '$m $bienJoue, mais $tc tire à côté' : lue != null ? '$m ${D.nom} a lu $lue : $tc force, à côté' : '$m Tir de $tc à côté',
      (_, Issue.contree) => lue != null ? '$m ${D.nom} a lu $lue : tir forcé de $tc, contré par ${defenseur!.court}' : '$m Tir de $tc contré par ${defenseur!.court}',
      (_, Issue.perte) => '$m Ballon perdu par $tc, récupéré par ${defenseur!.court}',
    };

    final vitD = moyD((j) => j.v(Attr.vitesse).toDouble()) /
        12 *
        (D.tactique.rythme == Rythme.rapide ? 1.3 : D.tactique.rythme == Rythme.lent ? 0.7 : 1);
    final contreSuivante = switch (issue) {
      Issue.perte => r.nextDouble() < 0.40 * vitD,
      Issue.arret => r.nextDouble() < 0.16 * vitD * (0.7 + gb.v(Attr.relance) / 30),
      Issue.aCote || Issue.contree => r.nextDouble() < 0.07 * vitD,
      Issue.but => false,
    } || (septSix && issue != Issue.but && r.nextDouble() < 0.55);
    if (septSix && issue != Issue.but && contreSuivante) _butVide = true;
    final idD = 1 - ia;
    if (issue == Issue.but) {
      _serieArrets[idD] = 0;
      _serieStops[idD] = 0;
      _serieButsEquipe[ia]++;
      _serieButsEquipe[idD] = 0;
      _serieButeur[ia] = _dernierButeur[ia] == tireur ? _serieButeur[ia] + 1 : 1;
      _dernierButeur[ia] = tireur;
      if (_serieButeur[ia] == 3 || _serieButeur[ia] == 5) {
        commentaires.add(_hasard([
          '$tc est intenable : ${_serieButeur[ia]} buts de suite pour ${A.nom} !',
          'Encore $tc ! La défense de ${D.nom} n\'a pas de solution.',
          '$tc a la main chaude : ${_serieButeur[ia]} buts consécutifs.',
        ]));
      }
      if (_serieButsEquipe[ia] == 4 || _serieButsEquipe[ia] == 6) {
        commentaires.add(_hasard([
          'Série de ${_serieButsEquipe[ia]}-0 pour ${A.nom} !',
          '${A.nom} déroule : ${_serieButsEquipe[ia]} buts sans réponse.',
        ]));
      }
    } else {
      _serieStops[idD]++;
      if (issue == Issue.arret) _serieArrets[idD]++;
      if (_serieArrets[idD] == 3 || _serieArrets[idD] == 5) {
        commentaires.add(_hasard([
          '${gb.court} multiplie les arrêts : ${_serieArrets[idD]} de suite !',
          '${gb.court} est en état de grâce dans les buts de ${D.nom}.',
          'Un mur ! ${gb.court} écœure les attaquants de ${A.nom}.',
        ]));
      } else if (_serieStops[idD] == 4 || _serieStops[idD] == 6) {
        commentaires.add(_hasard([
          'La défense de ${D.nom} enchaîne les bons ballons : ${_serieStops[idD]} attaques stoppées de suite.',
          '${D.nom} verrouille : ${A.nom} ne trouve plus la faille.',
        ]));
      }
    }
    List<Joueur> ordre(Camp c) {
      final l = [for (final p in ordrePostes) if (c.terrain[p] != null) c.terrain[p]!];
      final presents = c == D ? defenseurs : attaquants;
      c.enDefense.forEach((p, s) {
        final i = c.terrain[p] == null ? -1 : l.indexOf(c.terrain[p]!);
        if (i >= 0 && !l.contains(s) && presents.contains(s)) l[i] = s;
      });
      return l;
    }
    final pos = Possession(
      zone: zone, combinaison: combo, courses: enc?.courses ?? const {}, debutCourses: debutCourses,
      att: ia, type: type, issue: issue, passes: passes, tireur: tireur, defenseur: defenseur,
      exclu: exclu, blesse: blesse, posteBlesse: posteBlesse, gardien7: gardien7, absents: absents, terrainA: ordre(a), terrainB: ordre(b),
      miTemps: mt, debut: t, fin: fin, scoreA: scoreA, scoreB: scoreB, texte: texte,
      texteExclusion: texteExcl, texteBlessure: texteBless, texteCarton: texteCarton,
      commentaires: commentaires,
      texteChangement: chg.isEmpty ? null : '${minute(t)} Changements : $chg',
      finMiTemps: mt == 1 && fin >= limite, finMatch: mt == 2 && fin >= limite,
    );
    return (pos, contreSuivante);
  }

  Combinaison _choisirCombinaison(Camp A, Camp D, int ia, int ecart) {
    final annoncee = A.annoncee;
    A.annoncee = null;
    if (annoncee != null) return annoncee;
    final t = A.tactique;
    final prevue = ecart > 0 ? t.enSuperiorite : ecart < 0 ? t.enInferiorite : null;
    if (prevue != null && r.nextDouble() < 0.7) return prevue;
    final poids = t.combinaisons.isNotEmpty
        ? t.combinaisons
        : {
            for (final c in combinaisonsJouables)
              c: c == Combinaison.libre
                  ? 6.0
                  : c == Combinaison.decalage && ecart > 0 ? 4.0 : _face[c]![D.tactique.defense.index] >= 0 ? 1.5 : 0.6
          };
    final total = poids.values.fold(0.0, (s, x) => s + x);
    if (total <= 0) return Combinaison.libre;
    var x = r.nextDouble() * total;
    for (final e in poids.entries) {
      x -= e.value;
      if (x < 0) return e.key;
    }
    return Combinaison.libre;
  }

  // Qui fait quoi (null : il manque un joueur pour la jouer). [s] : les attaquants par poste.
  Enclenchement? _enclencher(Combinaison c, Map<Poste, Joueur> s) {
    final dc = s[Poste.dc], piv = s[Poste.piv];
    // Le côté du pivot ; un ailier qui rentre vient toujours de l'autre côté.
    final g = c == Combinaison.rentreeAid || (c != Combinaison.rentreeAig && r.nextBool());
    double v(double x) => g ? x : 20 - x; // x : mesuré depuis le côté du pivot
    final arrP = s[g ? Poste.arg : Poste.ard], arrO = s[g ? Poste.ard : Poste.arg], ailO = s[g ? Poste.aid : Poste.aig];
    final place = {if (piv != null) piv: (6.4, v(8))};
    switch (c) {
      case Combinaison.libre:
        return null;
      case Combinaison.croiseOppose:
        if (dc == null || arrO == null) return null;
        return Enclenchement([dc, arrO], {arrO: (0.6, 'loin'), dc: (0.2, 'loin'), if (ailO != null) ailO: (0.2, 'aile')},
            {...place, dc: (9.2, v(14)), arrO: (8.6, v(10.5))});
      case Combinaison.croisePivot:
        if (dc == null || arrP == null || piv == null) return null;
        return Enclenchement([dc, arrP], {piv: (0.6, 'pivot'), arrP: (0.3, 'loin'), dc: (0.1, 'loin')},
            {...place, dc: (9.2, v(6)), arrP: (8.6, v(9.5))});
      case Combinaison.ecran:
        if (arrP == null || piv == null) return null;
        return Enclenchement([if (dc != null) dc, arrP], {arrP: (0.75, 'loin'), piv: (0.25, 'pivot')},
            {piv: (6.4, v(6.5)), arrP: (9.0, v(7))});
      case Combinaison.rentreeAig || Combinaison.rentreeAid:
        if (ailO == null || arrO == null) return null;
        return Enclenchement([arrO, if (dc != null) dc],
            {ailO: (0.35, 'pivot'), if (piv != null) piv: (0.25, 'pivot'), arrO: (0.25, 'loin'), if (arrP != null) arrP: (0.15, 'loin')},
            {...place, ailO: (6.4, v(12.5))});
      case Combinaison.rentreeDemi:
        if (dc == null || arrO == null) return null;
        return Enclenchement([dc, arrO],
            {dc: (0.35, 'pivot'), if (piv != null) piv: (0.25, 'pivot'), arrO: (0.25, 'loin'), if (arrP != null) arrP: (0.15, 'loin')},
            {...place, dc: (6.4, v(12))});
      case Combinaison.decalage:
        if (ailO == null || arrO == null) return null;
        return Enclenchement([if (arrP != null) arrP, if (dc != null) dc, arrO],
            {ailO: (0.7, 'aile'), arrO: (0.2, 'loin'), if (piv != null) piv: (0.1, 'pivot')}, {...place, arrO: (8.6, v(14))});
      case Combinaison.duel:
        final l = [if (arrO != null) arrO, if (arrP != null) arrP, if (dc != null) dc];
        if (l.isEmpty) return null;
        final x = l.reduce((a, b) => a.v(Attr.feinte) >= b.v(Attr.feinte) ? a : b);
        return Enclenchement([if (dc != null && dc != x) dc, x], {x: (0.8, 'loin'), if (piv != null) piv: (0.2, 'pivot')}, {...place});
      case Combinaison.espagnole:
        // Le demi-centre part balle en main vers l'aile sans pivot, l'ailier coupe dans son dos.
        if (dc == null || ailO == null) return null;
        return Enclenchement([if (arrP != null) arrP, dc],
            {ailO: (0.65, 'pivot'), dc: (0.2, 'loin'), if (arrO != null) arrO: (0.15, 'loin')},
            {...place, dc: (9.0, v(15.0)), ailO: (6.8, v(13.2))});
      case Combinaison.yago:
        // Le pivot monte croiser avec le demi-centre et bloque le central : le demi-centre déborde.
        if (dc == null || piv == null) return null;
        return Enclenchement([if (arrP != null) arrP, dc],
            {dc: (0.6, 'pivot'), piv: (0.25, 'pivot'), if (arrO != null) arrO: (0.15, 'loin')},
            {piv: (7.6, v(10.5)), dc: (6.8, v(11.8))});
      case Combinaison.kempa:
        if (ailO == null || arrO == null) return null;
        return Enclenchement([if (dc != null) dc, arrO], {ailO: (1.0, 'aile')}, {...place, ailO: (4.0, v(16.5))});
    }
  }

  String _hasard(List<String> l) => l[r.nextInt(l.length)];

  String _texteGeste(String g, String t, String gb, bool reussi, bool septM) {
    if (septM) {
      return reussi
          ? _hasard(['Jet de 7 m : $t tente le lob… et trompe $gb ! Quel culot !', 'Lob sur jet de 7 m de $t : $gb est pris à contre-pied !'])
          : 'Jet de 7 m : $t tente le lob, mais $gb ne bouge pas et capte le ballon.';
    }
    return switch ((g, reussi)) {
      ('roucoulette', true) => _hasard(['Roucoulette de $t ! Le ballon rebondit et trompe $gb.', 'Magnifique roucoulette de $t, la salle se lève !']),
      ('roucoulette', false) => 'Roucoulette tentée par $t… trop appuyée, $gb s\'en saisit.',
      ('chabala', true) => _hasard(['Chabala de $t par-dessus $gb !', 'En face-à-face, $t lobe $gb d\'une chabala parfaite.']),
      ('chabala', false) => 'Chabala de $t, mais $gb n\'est pas dupe et reste debout.',
      ('lob', true) => _hasard(['Lob astucieux de $t : $gb est surpris !', 'Quelle finesse ! $t lobe $gb.']),
      _ => 'Lob raté de $t : le ballon file au-dessus.',
    };
  }

  Joueur hommeDuMatch() =>
      stats.keys.reduce((u, v) => stats[u]!.note(u) >= stats[v]!.note(v) ? u : v);
}
