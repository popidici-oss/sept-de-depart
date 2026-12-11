// Anime le match : chaque action devient une suite d'étapes (placement, passes, tir…)
// et les ronds glissent vers leurs places. Les remplaçants attendent sur le banc.
import 'dart:math';
import 'moteur.dart';

const double longueur = 40, largeur = 20;

class P {
  final double x, y;
  const P(this.x, this.y);
  P operator +(P o) => P(x + o.x, y + o.y);
  P operator -(P o) => P(x - o.x, y - o.y);
  P operator *(double k) => P(x * k, y * k);
  double get norme => sqrt(x * x + y * y);
  static P lerp(P a, P b, double t) => a + (b - a) * t;
}

class Annonce {
  final String texte;
  final int equipe; // 0, 1, ou -1 pour l'arbitre
  final bool important;
  const Annonce(this.texte, this.equipe, {this.important = false});
}

class Etape {
  final double duree;
  final Map<Joueur, P> cibles;
  final Joueur? balleA;
  final P? balleVers;
  final List<Annonce> annonces;
  final bool score;
  final bool arret; // le temps de jeu est arrêté
  final Set<Joueur> entrent, sortent;
  Etape(this.duree,
      {this.cibles = const {}, this.balleA, this.balleVers, this.annonces = const [], this.score = false,
      this.arret = false, this.entrent = const {}, this.sortent = const {}});
}

int sensAttaque(int equipe, int miTemps) => (equipe == 0) == (miTemps == 1) ? 1 : -1;

P point(int d, double u, double v) => d == 1 ? P(longueur - u, v) : P(u, largeur - v);

// Où se tient chaque attaquant : distance au but, position sur la largeur (0 à 20 m).
const positionsAttaque = _attaque;

const _attaque = {
  Poste.aig: (0.9, 1.3),
  Poste.arg: (9.6, 4.6),
  Poste.dc: (10.4, 10.0),
  Poste.ard: (9.6, 15.4),
  Poste.aid: (0.9, 18.7),
  Poste.piv: (6.4, 9.0),
};

// À [marge] mètres devant la ligne des 6 m (3 de plus : la ligne des 9 m).
double ligne6(double v, [double marge = 0.5]) {
  final dv = v < 8.5 ? 8.5 - v : (v > 11.5 ? v - 11.5 : 0.0);
  final r = 6 + marge;
  return dv >= r ? 0.4 : sqrt(r * r - dv * dv);
}

// Où se tient chaque place de la défense, selon le système (largeur, et distance au but pour les avancés).
const defenseSchema = {
  Systeme.d60: [
    (PlaceDef.extD, 2.2, null), (PlaceDef.deuxD, 5.4, null), (PlaceDef.centreD, 8.6, null),
    (PlaceDef.centreG, 11.4, null), (PlaceDef.deuxG, 14.6, null), (PlaceDef.extG, 17.8, null),
  ],
  Systeme.d51: [
    (PlaceDef.extD, 2.2, null), (PlaceDef.deuxD, 6.0, null), (PlaceDef.centreD, 10.0, null),
    (PlaceDef.deuxG, 14.0, null), (PlaceDef.extG, 17.8, null), (PlaceDef.centreG, 10.0, 9.3),
  ],
  Systeme.d321: [
    (PlaceDef.deuxD, 6.5, null), (PlaceDef.centreD, 10.0, null), (PlaceDef.deuxG, 13.5, null),
    (PlaceDef.extD, 3.2, 8.2), (PlaceDef.extG, 16.8, 8.2), (PlaceDef.centreG, 10.0, 10.8),
  ],
  Systeme.d42: [
    (PlaceDef.extD, 2.2, null), (PlaceDef.centreD, 8.0, null), (PlaceDef.centreG, 12.0, null),
    (PlaceDef.extG, 17.8, null), (PlaceDef.deuxD, 5.5, 9.0), (PlaceDef.deuxG, 14.5, 9.0),
  ],
};

class Lecteur {
  final Match m;
  final _r = Random(7);
  final pos = <Joueur, P>{};
  final _cibles = <Joueur, P>{};
  final surTerrain = <Joueur>{};
  P balle = const P(20, 10);
  P _balleDepart = const P(20, 10);
  Joueur? porteur;
  Possession? _p;
  List<Etape> _etapes = [];
  int _ie = 0;
  double _te = 0, _tPossession = 0, _dureePossession = 1;
  double horloge = 0;
  int scoreA = 0, scoreB = 0, miTemps = 1;
  final journal = <Annonce>[];
  bool fini = false;
  bool attente = false; // mi-temps : on attend que l'entraîneur relance le match

  Lecteur(this.m) {
    for (final (i, c) in [(0, m.a), (1, m.b)]) {
      final d = sensAttaque(i, 1);
      for (final j in c.feuille) {
        pos[j] = _banc(i, j);
      }
      for (final e in c.terrain.entries) {
        final j = e.value;
        surTerrain.add(j);
        if (e.key == Poste.gb) {
          pos[j] = point(d, 39.3, 10);
        } else {
          final (u, v) = _attaque[e.key]!;
          pos[j] = point(d, 20.5 + u * 0.9, v);
        }
      }
    }
    journal.add(Annonce('Coup d\'envoi ! ${m.a.nom} reçoit ${m.b.nom}.', -1, important: true));
    journal.add(Annonce(m.texteArbitres, -1));
    for (final t in m.avantMatch) {
      journal.add(Annonce(t, -1));
    }
    porteur = m.a.terrain[Poste.dc];
    if (porteur != null) pos[porteur!] = const P(20, 10);
    _cibles.addAll(pos);
  }

  Possession? get possession => _p;

  P _banc(int camp, Joueur j) {
    final c = m.eq(camp);
    final k = c.feuille.indexOf(j);
    return camp == 0 ? P(18.6 - k * 0.55, -1.8) : P(21.4 + k * 0.55, -1.8);
  }

  void avancer(double dt) {
    var garde = 0;
    while (dt > 1e-9 && !fini && garde++ < 100000) {
      if (_ie >= _etapes.length) {
        if (m.termine && (_p == null || _p!.finMatch)) {
          fini = true;
          return;
        }
        final p = m.suivante();
        if (p == null) {
          if (m.pauseMiTemps) attente = true;
          if (m.termine) fini = true;
          return;
        }
        attente = false;
        _p = p;
        miTemps = p.miTemps;
        _etapes = scenario(p);
        _ie = 0;
        _te = 0;
        _tPossession = 0;
        _dureePossession = _etapes.fold(0.0, (s, e) => s + (e.arret ? 0 : e.duree));
        continue;
      }
      final e = _etapes[_ie];
      if (_te == 0) _demarrer(e);
      final pas = min(dt, e.duree - _te);
      _bouger(pas);
      _te += pas;
      if (!e.arret) _tPossession += pas;
      dt -= pas;
      final p = _p!;
      horloge = p.debut + (p.fin - p.debut) * min(1.0, _tPossession / _dureePossession);
      final av = e.duree <= 0 ? 1.0 : min(1.0, _te / e.duree);
      if (e.balleA != null) {
        balle = P.lerp(_balleDepart, _mainDe(e.balleA!), av * (2 - av));
      } else if (e.balleVers != null) {
        balle = P.lerp(_balleDepart, e.balleVers!, av * (2 - av));
      } else if (porteur != null) {
        balle = _mainDe(porteur!);
      }
      if (_te >= e.duree - 1e-9) {
        if (e.balleA != null) porteur = e.balleA;
        _ie++;
        _te = 0;
      }
    }
  }

  // Joue tout le reste du match d'un coup (mi-temps comprise).
  void toutJouer() {
    m.reprendre();
    attente = false;
    var garde = 0;
    while (!fini && garde++ < 100) {
      avancer(1e9);
      if (attente) {
        m.reprendre();
        attente = false;
      }
    }
  }

  P _mainDe(Joueur j) => pos[j]! + const P(0.45, -0.45);

  void _demarrer(Etape e) {
    _cibles.addAll(e.cibles);
    surTerrain
      ..removeAll(e.sortent)
      ..addAll(e.entrent);
    journal.insertAll(0, e.annonces.reversed);
    if (e.score) {
      scoreA = _p!.scoreA;
      scoreB = _p!.scoreB;
    }
    if (e.balleA != null || e.balleVers != null) {
      _balleDepart = balle;
      porteur = null;
    }
  }

  void _bouger(double pas) {
    for (final j in pos.keys.toList()) {
      final c = _cibles[j];
      if (c == null) continue;
      final ecart = c - pos[j]!;
      final dist = ecart.norme;
      if (dist < 1e-6) continue;
      final v = j.poste == Poste.gb ? 11.0 : 13.0 * (0.8 + j.v(Attr.vitesse) / 50);
      final k = min(1.0, v * pas / dist);
      pos[j] = pos[j]! + ecart * k;
    }
  }

  // ------------------------------------------------------------ scénario d'une action

  Map<Joueur, P> _formation(Possession p, Joueur? tient,
      {Set<Joueur> absents = const {}, bool avance = false, bool jetFranc = false, bool courses = false}) {
    final ia = p.att;
    final tA = ia == 0 ? p.terrainA : p.terrainB, tD = ia == 0 ? p.terrainB : p.terrainA;
    final campA = m.eq(ia), campD = m.eq(1 - ia);
    final d = sensAttaque(ia, p.miTemps);
    final res = <Joueur, P>{};
    // Tout le monde au banc par défaut, puis les joueurs sur le terrain à leur place.
    for (final j in campA.feuille) {
      res[j] = _banc(ia, j);
    }
    for (final j in campD.feuille) {
      res[j] = _banc(1 - ia, j);
    }
    surTerrain
      ..clear()
      ..addAll(tA.where((j) => !absents.contains(j)))
      ..addAll(tD.where((j) => !absents.contains(j)));
    final postesA = {for (final e in campA.enDefense.entries) e.value: e.key, for (final e in campA.terrain.entries) e.value: e.key};
    final postesD = {for (final e in campD.enDefense.entries) e.value: e.key, for (final e in campD.terrain.entries) e.value: e.key};
    final vBalle = tient == null || tient.poste == Poste.gb ? 10.0 : (_attaque[postesA[tient] ?? tient.poste]?.$2 ?? 10.0);
    for (final j in tA) {
      if (absents.contains(j)) continue;
      final poste = postesA[j] ?? j.poste;
      if (poste == Poste.gb) {
        res[j] = point(d, 38.6, 10);
        continue;
      }
      var (u, v) = _attaque[poste]!;
      final course = courses ? p.courses[j] : null;
      if (course != null) (u, v) = course;
      if (j == tient && avance && course == null) u -= 1.3;
      v += (_r.nextDouble() - 0.5) * 0.8;
      // Personne dans la zone des 6 m ; sur un jet franc, aucun attaquant dans les 9 m.
      res[j] = point(d, max(u, ligne6(v, jetFranc ? 4 : 0.4)), v);
    }
    final decal = (vBalle - 10) * 0.22;
    final defs = tD.where((j) => !absents.contains(j) && (postesD[j] ?? j.poste) != Poste.gb).toList();
    final schema = defenseSchema[campD.tactique.defense]!;
    if (defs.length == 6 && !jetFranc) {
      final places = campD.placesDefenseurs(defs);
      final libres = [...defs];
      for (final (place, v0, u0) in schema) {
        final j = libres.firstWhere((x) => places[x] == place, orElse: () => libres.first);
        libres.remove(j);
        final v = v0 + decal;
        res[j] = point(d, u0 ?? ligne6(v), v);
      }
    } else {
      for (var i = 0; i < defs.length; i++) {
        final v = 2.6 + i * 14.8 / max(1, defs.length - 1) + decal;
        res[defs[i]] = point(d, ligne6(v), v);
      }
    }
    for (final j in tD) {
      if ((postesD[j] ?? j.poste) == Poste.gb) res[j] = point(d, 0.7, 10 + decal * 0.8);
    }
    return res;
  }

  P _elan(Possession p, Joueur t, String zone) {
    final d = sensAttaque(p.att, p.miTemps);
    final poste = m.eq(p.att).terrain.entries.where((e) => e.value == t).firstOrNull?.key ?? t.poste;
    final v0 = p.courses[t]?.$2 ?? _attaque[poste]?.$2 ?? 10.0;
    return switch (zone) {
      'pivot' => point(d, 5.6, 10),
      'aile' => point(d, 3.6, v0 < 10 ? 4.2 : 15.8),
      'ca' => point(d, 6.2, v0 < 10 ? 7.5 : 12.5),
      'sept' => point(d, 7.3, 10), // sans toucher la ligne des 7 m
      _ => point(d, 8.0, v0 + (10 - v0) * 0.25),
    };
  }

  List<Etape> scenario(Possession p) {
    final A = m.eq(p.att), D = m.eq(1 - p.att);
    final tD = p.att == 0 ? p.terrainB : p.terrainA;
    final d = sensAttaque(p.att, p.miTemps);
    final etapes = <Etape>[];
    var absents = p.absents;
    final t = p.tireur!;
    var zone = p.zone;
    final gbD = p.gardien7 ?? tD.firstWhere((j) => j.poste == Poste.gb, orElse: () => D.gardien);
    final debut = <Annonce>[
      if (p.texteChangement != null) Annonce(p.texteChangement!, -1),
    ];

    // Après un but, et au début de chaque mi-temps : engagement au centre du terrain.
    final i = m.possessions.lastIndexOf(p);
    final avant = i > 0 ? m.possessions[i - 1] : null;
    final engagement = p.type != TypeAttaque.contreAttaque && (avant == null || avant.but || avant.finMiTemps);
    if (engagement) {
      final tireurEng = p.passes.first;
      final cibles = _formation(p, null, absents: absents);
      final siens = (p.att == 0 ? p.terrainA : p.terrainB).where((j) => !absents.contains(j) && j != A.gardien && j != tireurEng).toList()
        ..sort((x, y) => (_attaque[x.poste]?.$2 ?? 10).compareTo(_attaque[y.poste]?.$2 ?? 10));
      // Les partenaires attendent dans leur moitié de terrain, étalés sur la largeur.
      for (var k = 0; k < siens.length; k++) {
        cibles[siens[k]] = point(d, k.isEven ? 21.2 : 23.5, 2 + k * 16 / max(1, siens.length - 1));
      }
      cibles[tireurEng] = const P(20, 10);
      etapes.add(Etape(1.5, cibles: cibles, balleA: tireurEng, annonces: [...debut]));
      etapes.add(Etape(0.25));
      if (siens.isNotEmpty) etapes.add(Etape(0.35, balleA: siens[siens.length ~/ 2]));
      debut.clear();
    }

    if (p.type == TypeAttaque.contreAttaque) {
      zone = 'ca';
      final cibles = _formation(p, null, absents: absents);
      for (final j in (p.att == 0 ? p.terrainA : p.terrainB)) {
        if (j == t || j.poste == Poste.gb || absents.contains(j)) continue;
        cibles[j] = P.lerp(cibles[j]!, const P(20, 10), 0.45);
      }
      cibles[t] = _elan(p, t, 'ca');
      etapes.add(Etape(1.7, cibles: cibles, balleA: t, annonces: debut));
    } else {
      etapes.add(Etape(1.9,
          cibles: _formation(p, p.passes.first, absents: absents), balleA: p.passes.first, annonces: debut));
      final faute = p.exclu != null || p.texteCarton != null;
      for (var i = 1; i < p.passes.length || (i == 1 && faute); i++) {
        if (i == 1 && faute) {
          // Sanction : temps arrêté, puis jet franc.
          if (p.exclu != null) absents = {...absents, p.exclu!};
          etapes.add(Etape(1.2,
              arret: true,
              cibles: _formation(p, p.passes.first, absents: absents, jetFranc: true),
              annonces: [
                for (final t in [p.texteCarton, p.texteExclusion]) if (t != null) Annonce(t, -1, important: true)
              ]));
        }
        if (i < p.passes.length) {
          etapes.add(Etape(0.55,
              cibles: _formation(p, p.passes[i], absents: absents, avance: true, courses: p.courses.isNotEmpty && i >= p.debutCourses), balleA: p.passes[i]));
        }
      }
    }

    if (p.issue == Issue.perte) {
      etapes.add(Etape(0.45, balleA: p.defenseur));
      etapes.add(Etape(0.6, annonces: [Annonce(p.texte, 1 - p.att)]));
    } else {
      if (p.type == TypeAttaque.septMetres) {
        zone = 'sept';
        final c = <Joueur, P>{};
        final siens = (p.att == 0 ? p.terrainA : p.terrainB).where((j) => !absents.contains(j)).toList();
        final autres = siens.where((j) => j != t && j.poste != Poste.gb).toList();
        final entrent = <Joueur>{}, sortent = <Joueur>{};
        final annonces = <Annonce>[];
        if (!siens.contains(t)) {
          // Le tireur attitré entre à la place d'un partenaire (du même poste si possible).
          final x = autres.firstWhere((j) => j.poste == t.poste, orElse: () => autres.last);
          autres.remove(x);
          entrent.add(t);
          sortent.add(x);
          c[x] = _banc(p.att, x);
          annonces.add(Annonce('${t.court} entre pour tirer le jet de 7 m.', p.att));
        }
        if (p.gardien7 != null) {
          final x = tD.firstWhere((j) => j.poste == Poste.gb, orElse: () => D.gardien);
          entrent.add(gbD);
          sortent.add(x);
          c[x] = _banc(1 - p.att, x);
          annonces.add(Annonce('${gbD.court} entre dans le but pour ce jet de 7 m.', 1 - p.att));
        }
        etapes.add(Etape(0.7, arret: true, annonces: [Annonce('Faute ! Jet de 7 m pour ${A.nom}', -1)]));
        // Tous les autres derrière la ligne des 9 m, à plus de 3 m du tireur, les deux équipes mêlées.
        final defs = tD.where((j) => !absents.contains(j) && j.poste != Poste.gb).toList();
        final rang = [
          for (var i = 0; i < max(defs.length, autres.length); i++) ...[
            if (i < defs.length) defs[i],
            if (i < autres.length) autres[i],
          ]
        ];
        for (var i = 0; i < rang.length; i++) {
          final v = 1.2 + i * 17.6 / max(1, rang.length - 1);
          c[rang[i]] = point(d, ligne6(v, 4.3), v);
        }
        c[t] = point(d, 7.9, 10);
        c[gbD] = point(d, 0.6, 10);
        etapes.add(Etape(entrent.isEmpty ? 1.5 : 2.4, arret: true, cibles: c, balleA: t, entrent: entrent, sortent: sortent, annonces: annonces));
      } else if (p.type == TypeAttaque.placee && p.passes.last != t) {
        etapes.add(Etape(0.5, balleA: t));
      }
      etapes.add(Etape(0.45, cibles: {t: _elan(p, t, zone)}));
      final rr = Random(p.debut.round() + 1);
      final arrivee = switch (p.issue) {
        Issue.but => (null, point(d, -0.6, 8.8 + rr.nextDouble() * 2.4)),
        Issue.arret => (gbD, null),
        Issue.contree => (p.defenseur, null),
        _ => (null, point(d, -1.0, rr.nextBool() ? 7.4 : 12.6)),
      };
      etapes.add(Etape(0.3, balleA: arrivee.$1, balleVers: arrivee.$2));
      etapes.add(Etape(p.but ? 1.0 : 0.7,
          annonces: [Annonce(p.texte, p.but ? p.att : 1 - p.att, important: p.but)], score: true));
    }
    if (p.commentaires.isNotEmpty) {
      etapes.add(Etape(0.9, annonces: [for (final c in p.commentaires) Annonce('» $c', -1, important: true)]));
    }
    if (p.texteBlessure != null) {
      etapes.add(Etape(1.4, annonces: [Annonce(p.texteBlessure!, -1, important: true)]));
    }
    if (p.finMiTemps) {
      final e = (p.scoreA - p.scoreB).abs();
      final qui = p.scoreA > p.scoreB ? m.a.nom : m.b.nom;
      final bilan = e == 0
          ? 'Égalité parfaite à la pause, tout reste à faire.'
          : e <= 2
              ? '$qui devant, mais rien n\'est joué.'
              : e <= 5
                  ? '$qui a pris l\'ascendant (+$e).'
                  : '$qui écrase la première période (+$e) !';
      etapes.add(Etape(2.0, annonces: [
        Annonce('Mi-temps : ${m.a.nom} ${p.scoreA} - ${p.scoreB} ${m.b.nom}. $bilan', -1, important: true)
      ]));
    }
    if (p.finMatch) {
      etapes.add(Etape(1.2, annonces: [
        Annonce('Fin du match ! ${m.a.nom} ${p.scoreA} - ${p.scoreB} ${m.b.nom}', -1, important: true)
      ]));
    }
    return etapes;
  }
}
