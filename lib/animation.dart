// Rejoue un match déjà calculé : chaque action devient une suite d'étapes
// (placement, passes, tir…) et les ronds glissent vers leurs places.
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
  final Joueur? balleA; // le ballon va vers ce joueur
  final P? balleVers; // le ballon va vers ce point
  final List<Annonce> annonces;
  final bool score; // affiche le nouveau score
  Etape(this.duree,
      {this.cibles = const {},
      this.balleA,
      this.balleVers,
      this.annonces = const [],
      this.score = false});
}

// Sens d'attaque : +1 vers le but de droite, -1 vers celui de gauche.
int sensAttaque(int equipe, int miTemps) => (equipe == 0) == (miTemps == 1) ? 1 : -1;

// u : distance à la ligne du but attaqué ; v : position en largeur, vue de l'attaquant.
P point(int d, double u, double v) =>
    d == 1 ? P(longueur - u, v) : P(u, largeur - v);

const _attaque = {
  Poste.aig: (0.9, 1.3),
  Poste.arg: (9.6, 4.6),
  Poste.dc: (10.4, 10.0),
  Poste.ard: (9.6, 15.4),
  Poste.aid: (0.9, 18.7),
  Poste.piv: (6.4, 9.0),
};

double ligne6(double v, [double marge = 0.5]) {
  final dv = v < 8.5 ? 8.5 - v : (v > 11.5 ? v - 11.5 : 0.0);
  final r = 6 + marge;
  return dv >= r ? 0.4 : sqrt(r * r - dv * dv);
}

// Places des défenseurs : (poste, v, u) ; u nul = sur la ligne des 6 m.
const _defense = {
  Systeme.d60: [
    (Poste.aid, 2.2, null), (Poste.ard, 5.4, null), (Poste.piv, 8.6, null),
    (Poste.dc, 11.4, null), (Poste.arg, 14.6, null), (Poste.aig, 17.8, null),
  ],
  Systeme.d51: [
    (Poste.aid, 2.2, null), (Poste.ard, 6.0, null), (Poste.piv, 10.0, null),
    (Poste.arg, 14.0, null), (Poste.aig, 17.8, null), (Poste.dc, 10.0, 9.3),
  ],
  Systeme.d321: [
    (Poste.ard, 6.5, null), (Poste.piv, 10.0, null), (Poste.arg, 13.5, null),
    (Poste.aid, 3.2, 8.2), (Poste.aig, 16.8, 8.2), (Poste.dc, 10.0, 10.8),
  ],
};

class Lecteur {
  final Match m;
  final _r = Random(7);
  final pos = <Joueur, P>{};
  final _cibles = <Joueur, P>{};
  P balle = const P(20, 10);
  P _balleDepart = const P(20, 10);
  Joueur? porteur;
  int _ip = -1;
  List<Etape> _etapes = [];
  int _ie = 0;
  double _te = 0, _tPossession = 0, _dureePossession = 1;
  double horloge = 0;
  int scoreA = 0, scoreB = 0, miTemps = 1;
  final journal = <Annonce>[];
  bool fini = false;
  bool attente = false; // mi-temps : la deuxième période n'est pas encore calculée

  Lecteur(this.m) {
    _placementInitial();
  }

  Possession? get possession => _ip >= 0 && _ip < m.possessions.length ? m.possessions[_ip] : null;

  void _placementInitial() {
    for (final (i, e) in [(0, m.a), (1, m.b)]) {
      final d = sensAttaque(i, 1);
      for (final j in e.joueurs) {
        if (j.poste == Poste.gb) {
          pos[j] = point(d, 39.3, 10);
        } else {
          final (u, v) = _attaque[j.poste]!;
          pos[j] = point(d, 20.5 + u * 0.9, v);
        }
      }
    }
    porteur = m.a.auPoste(Poste.dc);
    pos[porteur!] = const P(20, 10);
    balle = const P(20, 10);
    _cibles.addAll(pos);
  }

  // Avance l'animation de dt secondes (déjà multipliées par la vitesse choisie).
  void avancer(double dt) {
    var garde = 0;
    while (dt > 1e-9 && !fini && garde++ < 100000) {
      if (_ie >= _etapes.length) {
        if (_ip + 1 >= m.possessions.length) {
          if (m.termine) {
            fini = true;
          } else {
            attente = true;
          }
          return;
        }
        _ip++;
        attente = false;
        final p = m.possessions[_ip];
        miTemps = p.miTemps;
        _etapes = scenario(p);
        _ie = 0;
        _te = 0;
        _tPossession = 0;
        _dureePossession = _etapes.fold(0.0, (s, e) => s + e.duree);
        continue;
      }
      final e = _etapes[_ie];
      if (_te == 0) _demarrer(e);
      final pas = min(dt, e.duree - _te);
      _bouger(pas);
      _te += pas;
      _tPossession += pas;
      dt -= pas;
      final p = possession!;
      horloge = p.debut + (p.fin - p.debut) * min(1.0, _tPossession / _dureePossession);
      final avance = e.duree <= 0 ? 1.0 : min(1.0, _te / e.duree);
      if (e.balleA != null) {
        balle = P.lerp(_balleDepart, _mainDe(e.balleA!), _douceur(avance));
      } else if (e.balleVers != null) {
        balle = P.lerp(_balleDepart, e.balleVers!, _douceur(avance));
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

  void toutJouer() {
    m.simuler();
    attente = false;
    avancer(1e9);
  }

  double _douceur(double t) => t * (2 - t);

  P _mainDe(Joueur j) => pos[j]! + const P(0.45, -0.45);

  void _demarrer(Etape e) {
    _cibles.addAll(e.cibles);
    journal.insertAll(0, e.annonces.reversed);
    if (e.score) {
      scoreA = possession!.scoreA;
      scoreB = possession!.scoreB;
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
      final v = j.poste == Poste.gb ? 11.0 : 13.0 * (0.8 + j.vitesse / 50);
      final k = min(1.0, v * pas / dist);
      pos[j] = pos[j]! + ecart * k;
    }
  }

  // ------------------------------------------------------------ scénario d'une action

  P _banc(Equipe e, Joueur j) {
    final k = e.joueurs.indexOf(j);
    return e == m.a ? P(17.8 - k * 0.5, -1.7) : P(22.2 + k * 0.5, -1.7);
  }

  Map<Joueur, P> _formation(Possession p, Joueur? tient,
      {Set<Joueur> absents = const {}, bool avance = false}) {
    final A = m.eq(p.att), D = m.eq(1 - p.att);
    final d = sensAttaque(p.att, p.miTemps);
    final res = <Joueur, P>{};
    final vBalle = tient == null || tient.poste == Poste.gb
        ? 10.0
        : _attaque[tient.poste]!.$2;
    for (final j in A.champ) {
      if (absents.contains(j)) {
        res[j] = _banc(A, j);
        continue;
      }
      var (u, v) = _attaque[j.poste]!;
      if (j == tient && avance) u -= 1.3;
      res[j] = point(d, u, v + (_r.nextDouble() - 0.5) * 0.8);
    }
    res[A.gardien] = point(d, 38.6, 10);
    final presents = D.champ.where((j) => !absents.contains(j)).toList();
    for (final j in D.champ.where(absents.contains)) {
      res[j] = _banc(D, j);
    }
    final decal = (vBalle - 10) * 0.22;
    if (presents.length == 6) {
      for (final (poste, v0, u0) in _defense[D.systeme]!) {
        final j = D.auPoste(poste);
        final v = v0 + decal;
        res[j] = point(d, u0 ?? ligne6(v), v);
      }
    } else {
      // En infériorité numérique : tout le monde recule sur la ligne des 6 m.
      final ordre = _defense[Systeme.d60]!.map((s) => s.$1).toList();
      presents.sort((x, y) => ordre.indexOf(x.poste).compareTo(ordre.indexOf(y.poste)));
      for (var i = 0; i < presents.length; i++) {
        final v = 2.6 + i * 14.8 / max(1, presents.length - 1) + decal;
        res[presents[i]] = point(d, ligne6(v), v);
      }
    }
    res[D.gardien] = point(d, 0.7, 10 + decal * 0.8);
    return res;
  }

  P _elan(Possession p, Joueur t, String zone) {
    final d = sensAttaque(p.att, p.miTemps);
    final v0 = t.poste == Poste.gb ? 10.0 : _attaque[t.poste]!.$2;
    return switch (zone) {
      'pivot' => point(d, 5.6, 10),
      'aile' => point(d, 3.6, v0 < 10 ? 4.2 : 15.8),
      'ca' => point(d, 6.2, v0 < 10 ? 7.5 : 12.5),
      'sept' => point(d, 6.9, 10),
      _ => point(d, 8.0, v0 + (10 - v0) * 0.25),
    };
  }

  List<Etape> scenario(Possession p) {
    final A = m.eq(p.att), D = m.eq(1 - p.att);
    final d = sensAttaque(p.att, p.miTemps);
    final etapes = <Etape>[];
    var absents = p.absents;
    final t = p.tireur!;
    String zone = zoneDe(t.poste);

    if (p.type == TypeAttaque.contreAttaque) {
      zone = 'ca';
      final cibles = _formation(p, null, absents: absents);
      // Les attaquants sont encore en retard, sauf le joueur lancé.
      for (final j in A.champ.where((j) => !absents.contains(j) && j != t)) {
        final c = cibles[j]!;
        cibles[j] = P.lerp(c, const P(20, 10), 0.45);
      }
      cibles[t] = _elan(p, t, 'ca');
      etapes.add(Etape(1.7, cibles: cibles, balleA: t));
    } else {
      etapes.add(Etape(1.9, cibles: _formation(p, p.passes.first, absents: absents),
          balleA: p.passes.first));
      for (var i = 1; i < p.passes.length || (i == 1 && p.exclu != null); i++) {
        if (i == 1 && p.exclu != null) {
          absents = {...absents, p.exclu!};
          etapes.add(Etape(1.2,
              cibles: _formation(p, p.passes.first, absents: absents),
              annonces: [Annonce(p.texteExclusion!, -1, important: true)]));
        }
        if (i < p.passes.length) {
          etapes.add(Etape(0.55,
              cibles: _formation(p, p.passes[i], absents: absents, avance: true),
              balleA: p.passes[i]));
        }
      }
    }

    if (p.issue == Issue.perte) {
      etapes.add(Etape(0.45, balleA: p.defenseur));
      etapes.add(Etape(0.6, annonces: [Annonce(p.texte, 1 - p.att)]));
    } else {
      if (p.type == TypeAttaque.septMetres) {
        zone = 'sept';
        etapes.add(Etape(0.7, annonces: [Annonce('Faute ! Jet de 7 m pour ${A.nom}', -1)]));
        final c = <Joueur, P>{};
        final autres = A.champ.where((j) => !absents.contains(j) && j != t).toList();
        for (var i = 0; i < autres.length; i++) {
          c[autres[i]] = point(d, 10.2, 3 + i * 14 / max(1, autres.length - 1));
        }
        final defs = D.champ.where((j) => !absents.contains(j)).toList();
        for (var i = 0; i < defs.length; i++) {
          c[defs[i]] = point(d, 9.4, 3.5 + i * 13 / max(1, defs.length - 1));
        }
        c[t] = point(d, 7.6, 10);
        c[D.gardien] = point(d, 0.6, 10);
        etapes.add(Etape(1.4, cibles: c, balleA: t));
      } else if (p.type == TypeAttaque.placee && p.passes.last != t) {
        etapes.add(Etape(0.5, balleA: t));
      }
      etapes.add(Etape(0.45, cibles: {t: _elan(p, t, zone)}));
      final rr = Random(p.debut.round() + 1);
      final arrivee = switch (p.issue) {
        Issue.but => (null, point(d, -0.6, 8.8 + rr.nextDouble() * 2.4)),
        Issue.arret => (D.gardien, null),
        Issue.contree => (p.defenseur, null),
        _ => (null, point(d, -1.0, rr.nextBool() ? 7.4 : 12.6)),
      };
      etapes.add(Etape(0.3, balleA: arrivee.$1, balleVers: arrivee.$2));
      etapes.add(Etape(p.but ? 1.0 : 0.7,
          annonces: [Annonce(p.texte, p.but ? p.att : 1 - p.att, important: p.but)],
          score: true));
    }

    if (p.finMiTemps) {
      etapes.add(Etape(2.5, annonces: [
        Annonce('Mi-temps : ${m.a.nom} ${p.scoreA} - ${p.scoreB} ${m.b.nom}', -1,
            important: true)
      ]));
    }
    if (p.finMatch) {
      etapes.add(Etape(1.2, annonces: [
        Annonce('Fin du match ! ${m.a.nom} ${p.scoreA} - ${p.scoreB} ${m.b.nom}', -1,
            important: true)
      ]));
    }
    return etapes;
  }
}
