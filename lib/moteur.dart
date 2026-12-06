// Moteur du match : les joueurs, les équipes et la simulation d'un match de handball.
// Tout le match est calculé d'avance, action par action ; l'animation le rejoue ensuite.
import 'dart:math';

enum Poste { gb, aig, arg, dc, ard, aid, piv }

const abrPoste = {
  Poste.gb: 'GB',
  Poste.aig: 'AiG',
  Poste.arg: 'ArG',
  Poste.dc: 'DC',
  Poste.ard: 'ArD',
  Poste.aid: 'AiD',
  Poste.piv: 'Piv',
};

const nomPoste = {
  Poste.gb: 'Gardien',
  Poste.aig: 'Ailier gauche',
  Poste.arg: 'Arrière gauche',
  Poste.dc: 'Demi-centre',
  Poste.ard: 'Arrière droit',
  Poste.aid: 'Ailier droit',
  Poste.piv: 'Pivot',
};

enum Systeme { d60, d51, d321 }

const nomSysteme = {
  Systeme.d60: '6-0 (tous sur la ligne)',
  Systeme.d51: '5-1 (un défenseur avancé)',
  Systeme.d321: '3-2-1 (défense étagée)',
};

const aideSysteme = {
  Systeme.d60: 'Solide contre le pivot, mais laisse tirer de loin.',
  Systeme.d51: 'Équilibrée ; gêne un peu la circulation du ballon.',
  Systeme.d321: 'Agressive : vole des ballons et empêche les tirs de loin, '
      'mais ouvre des espaces au pivot et aux ailiers.',
};

class Joueur {
  final String prenom, nom;
  final Poste poste;
  final int numero, tir, passe, vitesse, defense, gardien, age;
  int forme; // 0 à 100 : baisse quand le joueur enchaîne les matchs
  int matchsSaison = 0, butsSaison = 0, arretsSaison = 0;
  Joueur(this.prenom, this.nom, this.poste, this.numero, this.tir, this.passe,
      this.vitesse, this.defense, this.gardien, this.age, [this.forme = 100]);
  String get court => '${prenom[0]}. $nom';
  // Note générale, de 1 à 20.
  int get note => poste == Poste.gb
      ? gardien
      : ((tir * 2 + passe + vitesse + defense) / 5).round();
  // Effet de la forme : un joueur épuisé perd jusqu'à 30 % de ses moyens.
  double get f => 0.7 + 0.3 * forme / 100;
  double get tirE => tir * f;
  double get passeE => passe * f;
  double get vitE => vitesse * f;
  double get defE => defense * f;
  double get gardienE => gardien * f;

  Map<String, dynamic> versJson() => {
        'p': prenom, 'n': nom, 'poste': poste.index, 'num': numero, 'tir': tir,
        'passe': passe, 'vit': vitesse, 'def': defense, 'gb': gardien, 'age': age,
        'forme': forme, 'ms': matchsSaison, 'bs': butsSaison, 'as': arretsSaison,
      };
  static Joueur depuisJson(Map<String, dynamic> j) => Joueur(
      j['p'], j['n'], Poste.values[j['poste']], j['num'], j['tir'], j['passe'],
      j['vit'], j['def'], j['gb'], j['age'], j['forme'])
    ..matchsSaison = j['ms']
    ..butsSaison = j['bs']
    ..arretsSaison = j['as'];
}

class Equipe {
  final String nom;
  final int couleur, niveau;
  final List<Joueur> effectif; // 14 joueurs : deux par poste
  List<Joueur> titulaires; // 7 joueurs, dans l'ordre des postes
  Systeme systeme;
  Equipe(this.nom, this.couleur, this.niveau, this.effectif, this.systeme)
      : titulaires = [] {
    compositionAuto();
  }
  // Pendant un match, seuls les titulaires jouent.
  List<Joueur> get joueurs => titulaires;
  Joueur get gardien => titulaires.firstWhere((j) => j.poste == Poste.gb);
  List<Joueur> get champ => titulaires.where((j) => j.poste != Poste.gb).toList();
  Joueur auPoste(Poste p) => titulaires.firstWhere((j) => j.poste == p);
  double moy(double Function(Joueur) f) =>
      champ.map(f).reduce((a, b) => a + b) / champ.length;
  List<Joueur> duPoste(Poste p) => effectif.where((j) => j.poste == p).toList();

  // Le meilleur joueur de chaque poste, en tenant compte de sa forme.
  void compositionAuto() {
    titulaires = [
      for (final p in ordrePostes)
        duPoste(p).reduce((u, v) => u.note * u.f >= v.note * v.f ? u : v)
    ];
  }

  void choisirTitulaire(Joueur j) {
    titulaires = [for (final t in titulaires) t.poste == j.poste ? j : t];
  }

  Map<String, dynamic> versJson() => {
        'nom': nom, 'couleur': couleur, 'niveau': niveau, 'systeme': systeme.index,
        'effectif': [for (final j in effectif) j.versJson()],
        'tit': [for (final t in titulaires) effectif.indexOf(t)],
      };
  static Equipe depuisJson(Map<String, dynamic> j) {
    final e = Equipe(j['nom'], j['couleur'], j['niveau'],
        [for (final x in j['effectif']) Joueur.depuisJson(x)], Systeme.values[j['systeme']]);
    e.titulaires = [for (final i in j['tit']) e.effectif[i]];
    return e;
  }
}

// ---------------------------------------------------------------- création des équipes

const _prenoms = [
  'Lucas', 'Hugo', 'Théo', 'Nathan', 'Louis', 'Enzo', 'Maxime', 'Thomas',
  'Antoine', 'Julien', 'Romain', 'Kévin', 'Yanis', 'Mathis', 'Samuel', 'Bastien',
  'Adrien', 'Quentin', 'Florian', 'Dylan', 'Rayan', 'Malik', 'Jules', 'Victor',
  'Arthur', 'Baptiste', 'Clément', 'Valentin', 'Noah', 'Gabriel', 'Mehdi', 'Simon',
  'Axel', 'Léo', 'Tom', 'Sacha', 'Nolan', 'Ethan', 'Erwan', 'Loïc', 'Damien', 'Cyril',
  'Karim', 'Ibrahim', 'Oscar', 'Paul', 'Marius', 'Timothée',
];

const _noms = [
  'Martin', 'Bernard', 'Durand', 'Petit', 'Moreau', 'Laurent', 'Garnier', 'Faure',
  'Rousseau', 'Blanc', 'Guérin', 'Muller', 'Henry', 'Roussel', 'Nicolas', 'Perrin',
  'Morin', 'Mathieu', 'Clément', 'Gauthier', 'Dumont', 'Lopez', 'Fontaine', 'Chevalier',
  'Robin', 'Masson', 'Sanchez', 'Gérard', 'Nguyen', 'Boyer', 'Denis', 'Lemaire',
  'Duval', 'Joly', 'Gautier', 'Roger', 'Roche', 'Roy', 'Noël', 'Meyer', 'Lucas',
  'Meunier', 'Jean', 'Perez', 'Marchand', 'Dufour', 'Blanchard', 'Barbier', 'Brun',
  'Dumas', 'Brunet', 'Schmitt', 'Leroux', 'Colin', 'Fernandez', 'Pierre', 'Renard',
  'Arnaud', 'Rolland', 'Caron', 'Aubert', 'Giraud', 'Leclerc', 'Vidal', 'Bourgeois',
  'Renaud', 'Lemoine', 'Picard', 'Gaillard', 'Philippe', 'Leclercq', 'Lacroix', 'Fabre',
  'Dupuis', 'Olivier', 'Rodriguez', 'Da Silva', 'Hubert', 'Louis', 'Charles', 'Guillot',
  'Rivière', 'Le Gall', 'Guillaume', 'Adam', 'Rey', 'Moulin', 'Gonzalez', 'Berger',
  'Lecomte', 'Ménard', 'Fleury', 'Deschamps', 'Carpentier', 'Julien', 'Benoît', 'Paris',
  'Maillard', 'Marchal', 'Aubry', 'Vasseur', 'Le Roux', 'Renault', 'Jacquet', 'Collet',
  'Prévost', 'Poirier', 'Charpentier', 'Royer', 'Huet', 'Baron', 'Dupont', 'Pons',
  'Paul', 'Laine', 'Carré', 'Breton', 'Rémy', 'Schneider', 'Perrot', 'Barré', 'Marty',
  'Cousin', 'Tessier', 'Bailly', 'Hamel', 'Lebrun', 'Bouvier', 'Klein', 'Lefort',
  'Marechal', 'Bertrand', 'Gilbert', 'Bonnet', 'Lambert', 'Leroy', 'Girard', 'André',
  'Mercier', 'Dupuy', 'Chevallier', 'Bertin', 'Lejeune', 'Germain', 'Besson', 'Collin',
  'Leblanc', 'Weber', 'Bailleul', 'Hoarau', 'Ferrand', 'Millet', 'Tanguy', 'Bouchet',
  'Morel', 'Hervé', 'Pichon', 'Raynaud', 'Delmas', 'Cordier', 'Langlois',
  'Texier', 'Vallet', 'Bousquet', 'Poulain', 'Guichard', 'Lefèvre', 'Masse', 'Chauvin',
  'Bodin', 'Lebon', 'Pasquier', 'Gros', 'Grondin', 'Hoareau', 'Navarro', 'Ollivier',
  'Rossi', 'Martinez', 'Barthélémy', 'Chartier', 'Léger', 'Thibault', 'Boucher', 'Didier',
  'Laporte', 'Joubert', 'Sauvage', 'Bègue', 'Devaux', 'Maury', 'Évrard', 'Tissot',
  'Camus', 'Bigot', 'Payet', 'Bouvet', 'Lacoste', 'Bourdon', 'Grenier', 'Hardy',
  'Diallo', 'Traoré', 'Mendy', 'Kone', 'Benali', 'Haddad', 'Costa', 'Ferreira',
];

// Bonus par poste : tir, passe, vitesse, défense, gardien.
const _bonus = {
  Poste.gb: [-7, -4, -5, -6, 0],
  Poste.aig: [1, -1, 4, -1, -12],
  Poste.aid: [1, -1, 4, -1, -12],
  Poste.arg: [3, 1, 0, 1, -12],
  Poste.ard: [3, 1, 0, 1, -12],
  Poste.dc: [1, 4, 1, 0, -12],
  Poste.piv: [1, -1, -2, 3, -12],
};

const ordrePostes = [
  Poste.gb, Poste.aig, Poste.arg, Poste.dc, Poste.ard, Poste.aid, Poste.piv
];

// Une équipe de 14 joueurs : pour chaque poste, un titulaire et un remplaçant un peu moins bon.
Equipe genererEquipe(Random r, String nom, int couleur, Systeme systeme,
    {int niveau = 12, Set<String>? nomsPris}) {
  final pris = nomsPris ?? <String>{};
  final numeros = <int>{};
  int numero(bool gb) {
    while (true) {
      final n = gb ? const [1, 12, 16, 22, 30][r.nextInt(5)] : 2 + r.nextInt(33);
      if (numeros.add(n)) return n;
    }
  }

  final joueurs = <Joueur>[];
  for (final p in ordrePostes) {
    for (final remplacant in [false, true]) {
      final niv = niveau - (remplacant ? 2 : 0);
      int val(int bonus) => (niv + bonus + r.nextInt(7) - 3).clamp(1, 20);
      String n;
      do {
        n = _noms[r.nextInt(_noms.length)];
      } while (!pris.add(n));
      final b = _bonus[p]!;
      joueurs.add(Joueur(_prenoms[r.nextInt(_prenoms.length)], n, p, numero(p == Poste.gb),
          val(b[0]), val(b[1]), val(b[2]), val(b[3]), val(b[4]), 18 + r.nextInt(17)));
    }
  }
  return Equipe(nom, couleur, niveau, joueurs, systeme);
}

// ---------------------------------------------------------------- le match

enum TypeAttaque { placee, contreAttaque, septMetres }

enum Issue { but, arret, aCote, contree, perte }

class Possession {
  final int att; // 0 : équipe A attaque, 1 : équipe B
  final TypeAttaque type;
  final Issue issue;
  final List<Joueur> passes; // porteurs successifs du ballon
  final Joueur? tireur; // tireur, ou joueur qui perd le ballon
  final Joueur? defenseur; // intercepteur ou contreur
  final Joueur? exclu; // défenseur exclu 2 minutes pendant l'action
  final Set<Joueur> absents; // joueurs exclus au début de l'action
  final int miTemps;
  final double debut, fin; // secondes de jeu
  final int scoreA, scoreB; // score après l'action
  final String texte;
  final String? texteExclusion;
  final bool finMiTemps, finMatch;
  Possession({
    required this.att,
    required this.type,
    required this.issue,
    required this.passes,
    required this.tireur,
    required this.defenseur,
    required this.exclu,
    required this.absents,
    required this.miTemps,
    required this.debut,
    required this.fin,
    required this.scoreA,
    required this.scoreB,
    required this.texte,
    required this.texteExclusion,
    required this.finMiTemps,
    required this.finMatch,
  });
  bool get but => issue == Issue.but;
}

class Stat {
  int buts = 0, tirs = 0, arrets = 0, tirsCadresSubis = 0, exclusions = 0;
  int septM = 0, septMBut = 0;
}

String minute(double t) => "${min(60, (t / 60).floor() + 1)}'";

// Réglages de chaque défense : modification de la réussite selon la zone de tir.
const _modTir = {
  Systeme.d60: {'loin': 0.05, 'pivot': -0.08, 'aile': 0.0},
  Systeme.d51: {'loin': 0.0, 'pivot': 0.0, 'aile': 0.02},
  Systeme.d321: {'loin': -0.07, 'pivot': 0.08, 'aile': 0.05},
};
const _modPerte = {Systeme.d60: -0.01, Systeme.d51: 0.02, Systeme.d321: 0.05};
const _base = {'loin': 0.44, 'pivot': 0.63, 'aile': 0.53, 'ca': 0.76, 'sept': 0.72};

String zoneDe(Poste p) => switch (p) {
      Poste.arg || Poste.dc || Poste.ard => 'loin',
      Poste.piv => 'pivot',
      _ => 'aile',
    };

class Match {
  final Equipe a, b;
  final Random r;
  final possessions = <Possession>[];
  final stats = <Joueur, Stat>{};
  int scoreA = 0, scoreB = 0, miA = 0, miB = 0;
  final _exclusions = <Joueur, double>{}; // joueur -> fin de l'exclusion

  late final int couleurA = a.couleur, couleurB = _couleurExterieur();

  int _couleurExterieur() {
    int c(int x, int dec) => (x >> dec) & 0xFF;
    final d = sqrt(pow(c(a.couleur, 16) - c(b.couleur, 16), 2) +
        pow(c(a.couleur, 8) - c(b.couleur, 8), 2) +
        pow(c(a.couleur, 0) - c(b.couleur, 0), 2));
    if (d > 150) return b.couleur;
    // Maillots trop proches : l'équipe qui se déplace joue en blanc (ou en noir).
    final clair = c(a.couleur, 16) + c(a.couleur, 8) + c(a.couleur, 0) > 500;
    return clair ? 0xFF263238 : 0xFFF5F5F5;
  }

  Match(this.a, this.b, this.r) {
    for (final j in [...a.joueurs, ...b.joueurs]) {
      stats[j] = Stat();
    }
  }

  Equipe eq(int i) => i == 0 ? a : b;

  double _t = 0;
  int _att = 0;
  bool _contre = false;

  bool get termine => possessions.isNotEmpty && possessions.last.finMatch;
  bool get premiereJouee => possessions.any((p) => p.finMiTemps);

  void simuler() {
    if (!premiereJouee) simulerMiTemps(1);
    if (!termine) simulerMiTemps(2);
  }

  // Calcule une mi-temps entière (on peut changer de défense entre les deux).
  void simulerMiTemps(int mt) {
    if (mt == 2) {
      _t = 1800;
      _att = 1;
      _contre = false;
    }
    final limite = mt == 1 ? 1800.0 : 3600.0;
    while (true) {
      _exclusions.removeWhere((j, f) => f <= _t);
      final res = _action(_att, _t, mt, _contre, limite);
      possessions.add(res.$1);
      _contre = res.$2;
      _t = res.$1.fin;
      _att = 1 - _att;
      if (res.$1.finMatch) break;
      if (res.$1.finMiTemps) {
        miA = scoreA;
        miB = scoreB;
        break;
      }
    }
  }

  (Possession, bool) _action(int ia, double t, int mt, bool contre, double limite) {
    final A = eq(ia), D = eq(1 - ia);
    final absents = _exclusions.keys.toSet();
    final attaquants = A.champ.where((j) => !absents.contains(j)).toList();
    final defenseurs = D.champ.where((j) => !absents.contains(j)).toList();
    final gb = D.gardien;
    var type = contre ? TypeAttaque.contreAttaque : TypeAttaque.placee;
    final duree = contre ? 6 + r.nextDouble() * 5 : 22 + r.nextDouble() * 26;
    final fin = min(t + duree, limite);
    final passes = <Joueur>[];
    Joueur? tireur, defenseur, exclu;
    String? texteExcl;
    Issue issue;
    String zone;

    Joueur auHasard(List<Joueur> l, double Function(Joueur) poids) {
      final total = l.fold<double>(0, (s, j) => s + poids(j));
      var x = r.nextDouble() * total;
      for (final j in l) {
        x -= poids(j);
        if (x <= 0) return j;
      }
      return l.last;
    }

    if (type == TypeAttaque.contreAttaque) {
      tireur = auHasard(attaquants, (j) {
        final aile = j.poste == Poste.aig || j.poste == Poste.aid;
        return pow(j.vitE, 2) * (aile ? 3 : 1).toDouble();
      });
      passes.add(tireur);
      zone = 'ca';
      if (r.nextDouble() < 0.08) {
        issue = Issue.perte;
        defenseur = auHasard(defenseurs, (j) => j.vitE);
      } else {
        issue = Issue.but; // décidé plus bas
      }
    } else {
      final arrieres = attaquants
          .where((j) => j.poste == Poste.arg || j.poste == Poste.dc || j.poste == Poste.ard)
          .toList();
      final circuit = arrieres.isNotEmpty ? arrieres : attaquants;
      Joueur porteur = circuit.firstWhere((j) => j.poste == Poste.dc,
          orElse: () => circuit.first);
      passes.add(porteur);
      final nb = 2 + r.nextInt(4);
      for (var i = 0; i < nb; i++) {
        final choix = (r.nextDouble() < 0.15 ? attaquants : circuit)
            .where((j) => j != porteur)
            .toList();
        if (choix.isEmpty) break;
        porteur = choix[r.nextInt(choix.length)];
        passes.add(porteur);
      }
      // Faute grossière : exclusion de 2 minutes.
      if (r.nextDouble() < 0.06 && defenseurs.length > 4) {
        exclu = auHasard(defenseurs, (j) => 25.0 - j.defE);
        defenseurs.remove(exclu);
        _exclusions[exclu] = t + duree * 0.4 + 120;
        stats[exclu]!.exclusions++;
        texteExcl = "${minute(t + duree * 0.4)} Exclusion 2 min : ${exclu.court} (${D.nom})";
      }
      final ecart = attaquants.length - defenseurs.length;
      final pPerte = 0.10 +
          (D.moy((j) => j.defE) - A.moy((j) => j.passeE)) * 0.008 +
          _modPerte[D.systeme]! -
          ecart * 0.02;
      final pSept = 0.075 + (exclu != null ? 0.3 : 0);
      final x = r.nextDouble();
      if (x < pPerte) {
        issue = Issue.perte;
        tireur = passes.last;
        defenseur = auHasard(defenseurs, (j) => j.defE);
        zone = 'loin';
      } else if (x < pPerte + pSept) {
        type = TypeAttaque.septMetres;
        // Le tireur attitré, ou parfois le deuxième meilleur tireur.
        final tireurs = [...attaquants]..sort((u, v) => v.tir.compareTo(u.tir));
        tireur = tireurs[r.nextDouble() < 0.7 || tireurs.length < 2 ? 0 : 1];
        zone = 'sept';
        issue = Issue.but;
      } else {
        tireur = auHasard(attaquants, (j) {
          final p = switch (j.poste) {
            Poste.arg || Poste.ard => 0.19,
            Poste.dc => 0.15,
            Poste.piv => 0.18,
            _ => 0.145,
          };
          final zm = _modTir[D.systeme]![zoneDe(j.poste)]!;
          return p * (j.tirE / 12) * (1 + zm * 3);
        });
        if (passes.last != tireur) passes.add(tireur);
        zone = zoneDe(tireur.poste);
        issue = Issue.but;
      }
    }

    // Le tir.
    if (issue != Issue.perte) {
      final ecart = attaquants.length - defenseurs.length;
      final placee = zone == 'loin' || zone == 'pivot' || zone == 'aile';
      var p = _base[zone]! +
          (placee ? _modTir[D.systeme]![zone]! : 0) +
          (tireur!.tirE - gb.gardienE) * 0.013 +
          (placee ? (A.moy((j) => j.passeE) - D.moy((j) => j.defE)) * 0.006 : 0) +
          ecart * 0.07 +
          (ia == 0 ? 0.015 : 0); // avantage du terrain
      p = p.clamp(0.12, 0.93);
      final st = stats[tireur]!;
      st.tirs++;
      if (zone == 'sept') st.septM++;
      if (r.nextDouble() < p) {
        issue = Issue.but;
        st.buts++;
        if (zone == 'sept') st.septMBut++;
        stats[gb]!.tirsCadresSubis++;
        if (ia == 0) {
          scoreA++;
        } else {
          scoreB++;
        }
      } else {
        final y = r.nextDouble();
        if (zone == 'loin' && y < 0.25) {
          issue = Issue.contree;
          defenseur = defenseurs[r.nextInt(defenseurs.length)];
        } else if (y < 0.30) {
          issue = Issue.aCote;
        } else {
          issue = Issue.arret;
          stats[gb]!.arrets++;
          stats[gb]!.tirsCadresSubis++;
        }
      }
    }

    final tc = tireur!.court;
    final m = minute(fin);
    final texte = switch ((type, issue)) {
      (TypeAttaque.septMetres, Issue.but) => '$m Jet de 7 m transformé par $tc',
      (TypeAttaque.septMetres, Issue.arret) => '$m Jet de 7 m de $tc arrêté par ${gb.court} !',
      (TypeAttaque.septMetres, _) => '$m Jet de 7 m de $tc sur le poteau',
      (TypeAttaque.contreAttaque, Issue.but) => '$m But en contre-attaque de $tc',
      (_, Issue.but) => '$m But de $tc (${abrPoste[tireur.poste]})',
      (_, Issue.arret) => '$m Arrêt de ${gb.court} devant $tc',
      (_, Issue.aCote) => '$m Tir de $tc à côté',
      (_, Issue.contree) => '$m Tir de $tc contré par ${defenseur!.court}',
      (_, Issue.perte) => '$m Ballon perdu par $tc, récupéré par ${defenseur!.court}',
    };

    final double vitD = D.moy((j) => j.vitE) / 12;
    final contreSuivante = switch (issue) {
      Issue.perte => r.nextDouble() < 0.40 * vitD,
      Issue.arret => r.nextDouble() < 0.16 * vitD,
      Issue.aCote || Issue.contree => r.nextDouble() < 0.07 * vitD,
      Issue.but => false,
    };

    final pos = Possession(
      att: ia,
      type: type,
      issue: issue,
      passes: passes,
      tireur: tireur,
      defenseur: defenseur,
      exclu: exclu,
      absents: absents,
      miTemps: mt,
      debut: t,
      fin: fin,
      scoreA: scoreA,
      scoreB: scoreB,
      texte: texte,
      texteExclusion: texteExcl,
      finMiTemps: mt == 1 && fin >= limite,
      finMatch: mt == 2 && fin >= limite,
    );
    return (pos, contreSuivante);
  }

  Joueur hommeDuMatch() {
    double note(Joueur j) {
      final s = stats[j]!;
      return s.buts * 1.0 + s.arrets * 0.6 - (s.tirs - s.buts) * 0.3;
    }

    return stats.keys.reduce((u, v) => note(u) >= note(v) ? u : v);
  }
}
