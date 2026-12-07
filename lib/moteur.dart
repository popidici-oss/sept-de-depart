// Moteur du match. Les actions sont calculées une par une, au fur et à mesure :
// on peut donc changer de tactique à la mi-temps ou pendant un temps mort.
import 'dart:math';
import 'modele/joueur.dart';
import 'modele/club.dart';

export 'modele/joueur.dart';
export 'modele/club.dart'
    show Systeme, nomSysteme, aideSysteme, Style, nomStyle, Rythme, nomRythme, Tactique, SeptSix, nomSeptSix;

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
  int jaunes = 0; // avertissements de l'équipe (3 au maximum)
  Camp(this.nom, this.couleur, this.feuille, this.tactique,
      {List<Joueur>? titulaires, this.cohesion = 0.7, this.maitriseDef = 0.6,
      this.maitriseAtt = 0.6, this.poids = 0.5, this.vivacite = 1.0}) {
    for (final j in feuille) {
      fatigue[j] = 0;
    }
    for (final p in ordrePostes) {
      final choisi = titulaires?.where((j) => j.poste == p && feuille.contains(j)).firstOrNull;
      final j = choisi ?? meilleur(p, const {});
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
  List<Joueur> get champ =>
      [for (final p in ordrePostes.skip(1)) if (terrain[p] != null) terrain[p]!];
}

enum TypeAttaque { placee, contreAttaque, septMetres }

enum Issue { but, arret, aCote, contree, perte }

class Possession {
  final int att; // 0 : équipe A attaque ; 1 : équipe B
  final TypeAttaque type;
  final Issue issue;
  final List<Joueur> passes;
  final Joueur? tireur, defenseur, exclu, blesse;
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
  // Spécialiste défensif exclu : il occupe une place du terrain (son équipe joue bien à un de moins
  // en attaque aussi), à rendre au joueur qu'il remplaçait quand il a purgé ses 2 minutes.
  final _aRendre = <Joueur, (Camp, Poste, Joueur)>{};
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
              ? 'exclu 2 minutes, impossible de le remplacer pour l\'instant.'
              : null;

  // Changement imposé par l'entraîneur : un remplacement, ou deux joueurs du terrain qui échangent
  // leurs postes. Rend le texte à annoncer, ou null si c'est impossible.
  String? changer(int camp, Joueur x, Joueur y) {
    final c = eq(camp);
    if (x == y || indisponible(x) != null || indisponible(y) != null) return null;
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

  // Changement demandé en plein jeu : le match continue, il se fera au début de la prochaine attaque
  // de l'équipe, sauf contre-attaque. Redemander le même changement l'annule. Rend false si impossible.
  bool demander(int camp, Joueur x, Joueur y) {
    final c = eq(camp);
    if (x == y || indisponible(x) != null || indisponible(y) != null) return false;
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
      if ([x, y].any((j) => _exclusions.containsKey(j) && !disqualifies.contains(j))) continue; // après ses 2 minutes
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
    var k = j.condition * (touches.contains(j) ? 0.85 : 1) * (1 - fat * 0.25) * (_humeur[j] ?? 1) * (0.96 + 0.06 * eq(camp).cohesion);
    if (_t > 2700 && (scoreA - scoreB).abs() <= 2) k *= 1 + j.infoP.pression;
    return k;
  }

  // Calcule l'action suivante (null à la mi-temps ou à la fin).
  Possession? suivante() {
    if (termine || pauseMiTemps) return null;
    final limite = _mt == 1 ? 1800.0 : 3600.0;
    _exclusions.removeWhere((j, f) => f <= _t);
    for (final j in _aRendre.keys.where((j) => !_exclusions.containsKey(j)).toList()) {
      final (c, p, ancien) = _aRendre.remove(j)!;
      if (c.terrain[p] != j) continue;
      c.terrain.remove(p);
      final libre = indisponible(ancien) == null && !c.terrain.values.contains(ancien);
      c.terrain[p] = libre ? ancien : c.meilleur(p, {...blesses, ...disqualifies, ..._exclusions.keys}) ?? j;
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
    final p = _action(_att, _t, _mt, _contre, limite, _contre ? const [] : _faireChangements(_att));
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
        final e = j.poste == Poste.gb ? 0.35 : 1.6 - j.v(Attr.endurance) / 20;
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
    final reserves = {for (final v in c.partage.values) ...[v.$1, v.$2], ...c.enDefense.values};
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
    double kA(Joueur j) => _k(j, ia) * (j == marque ? 0.85 : 1);
    double kD(Joueur j) => _k(j, 1 - ia) * (j.desinteret == Desinteret.defense ? 0.94 : 1);
    double moyA(double Function(Joueur) f) =>
        attaquants.fold(0.0, (s, j) => s + f(j) * kA(j)) / max(1, attaquants.length);
    double moyD(double Function(Joueur) f) =>
        defenseurs.fold(0.0, (s, j) => s + f(j) * kD(j)) / max(1, defenseurs.length);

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
          .where((j) => j.poste == Poste.arg || j.poste == Poste.dc || j.poste == Poste.ard)
          .toList();
      final circuit = arrieres.isNotEmpty ? arrieres : attaquants;
      Joueur porteur =
          circuit.firstWhere((j) => j.poste == Poste.dc, orElse: () => circuit.first);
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
          _aRendre[exclu] = (D, place, sorti);
        }
      }
      final ecart = attaquants.length + (septSix ? 1 : 0) - defenseurs.length;
      final pPerte = 0.10 +
          (moyD((j) => j.v(Attr.interception) * 0.5 + j.defense * 0.5) - moyA((j) => j.jeuPasse)) *
              0.008 +
          _modPerte[D.tactique.defense]! * (0.3 + 0.7 * D.maitriseDef) -
          (A.maitriseAtt - 0.5) * 0.05 * A.poids +
          (D.maitriseDef - 0.5) * 0.04 * D.poids +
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
        tireur = auHasard(attaquants, (j) {
          var p = switch (j.poste) {
            Poste.arg || Poste.ard => 0.19,
            Poste.dc => 0.15,
            Poste.piv => 0.18,
            _ => 0.145,
          };
          final z = zoneDe(j.poste);
          if (st == Style.loin && z == 'loin') p *= 1.35;
          if (st == Style.pivot && z == 'pivot') p *= 1.6;
          if (st == Style.ailes && z == 'aile') p *= 1.6;
          final zm = _modTir[D.tactique.defense]![z]!;
          final val = z == 'loin' ? j.tirLoin : z == 'pivot' ? j.tirPivot : j.tirAile;
          return p * (val * kA(j) / 12) * (1 + zm * 3) * (j == marque ? 0.6 : 1);
        });
        if (passes.last != tireur) passes.add(tireur);
        zone = zoneDe(tireur.poste);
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
          (placee ? _modTir[D.tactique.defense]![zone]! * (0.3 + 0.7 * D.maitriseDef) : 0) +
          (placee ? (A.maitriseAtt - 0.5) * 0.06 * A.poids - (D.maitriseDef - 0.5) * 0.06 * D.poids : 0) +
          (valTir * kA(tireur) - valGb) * 0.013 +
          (placee ? (moyA((j) => j.jeuPasse) - moyD((j) => j.defense)) * 0.006 : 0) +
          ecart * 0.07 +
          ((ia == 0) == domicileA ? bonusDomicile : 0) +
          (marque != null && tireur != marque ? 0.015 : 0);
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

    final tc = tireur.court;
    final m = minute(fin);
    final sur = passeur == null ? '' : ', passe de ${passeur.court}';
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
      (_, Issue.but) => '$m But de $tc (${abrPoste[tireur.poste]})$sur',
      (_, Issue.arret) => '$m Arrêt de ${gb.court} devant $tc',
      (_, Issue.aCote) => '$m Tir de $tc à côté',
      (_, Issue.contree) => '$m Tir de $tc contré par ${defenseur!.court}',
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
