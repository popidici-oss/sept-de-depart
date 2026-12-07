// Coupes d'Europe (noms inventés) : les meilleurs clubs de France, d'Allemagne, d'Espagne et
// les champions des autres pays. Phase de poules (4 poules de 4, matchs aller et retour),
// puis quarts et demies en aller-retour, finale sur terrain neutre.
import 'dart:math';
import '../moteur.dart' show Match;
import 'coupes.dart';
import 'monde.dart';
import 'vie.dart';

class CoupeEurope {
  final String nom;
  List<int> restants; // équipes encore en course
  int tour = 0; // tours à élimination directe déjà joués (manches comprises)
  final List<List<Rencontre>> tours = []; // matchs à élimination directe (une liste par manche)
  final List<List<int>> groupes = []; // phase de poules
  final List<List<Rencontre>> matchsGroupes = []; // une liste par journée de poule
  int etape = 0; // dates déjà jouées
  bool retour = false; // la prochaine manche est un match retour
  final List<int> dates = []; // semaines où l'on joue (calculées en début de saison)
  CoupeEurope(this.nom, this.restants);

  bool get enPoules => groupes.isNotEmpty && etape < 6;

  Map<String, dynamic> versJson() => {
        'n': nom, 'r': restants, 't': tour,
        'h': [for (final t in tours) [for (final x in t) x.versJson()]],
        'g': groupes, 'mg': [for (final t in matchsGroupes) [for (final x in t) x.versJson()]],
        'e': etape, 'ar': retour, 'd': dates,
      };
  static CoupeEurope depuisJson(Map<String, dynamic> j) {
    List<List<Rencontre>> lire(List? l) => [
          for (final t in l ?? []) [for (final x in t) Rencontre(x[0], x[1], x[2], x[3])]
        ];
    final c = CoupeEurope(j['n'], List<int>.from(j['r']))
      ..tour = j['t']
      ..etape = j['e'] ?? 0
      ..retour = j['ar'] ?? false;
    c.tours.addAll(lire(j['h']));
    c.matchsGroupes.addAll(lire(j['mg']));
    for (final g in j['g'] ?? []) {
      c.groupes.add(List<int>.from(g));
    }
    c.dates.addAll(List<int>.from(j['d'] ?? []));
    return c;
  }
}

const nomsCoupesEurope = ['Coupe d\'Europe des clubs champions', 'Coupe d\'Europe des clubs'];
const lettresPoules = ['A', 'B', 'C', 'D'];

// Classement final (ou, à défaut, selon la force) de la première division de chaque pays.
Map<String, List<int>> _classementsElite(Monde m, Random r) {
  final res = <String, List<int>>{};
  for (final d in m.divisions.where((d) => d.niveau == 1 && d.poules.isNotEmpty)) {
    final p = d.poules.first;
    final joue = p.journees.any((j) => j.any((x) => x.jouee));
    final ordre = joue
        ? [for (final l in m.classement(p)) l.equipe]
        : ([...p.equipes]..sort((a, b) => m.equipes[b].force.compareTo(m.equipes[a].force)));
    res[d.pays] = ordre;
  }
  return res;
}

// Tirage des poules : une tête de série par poule, pas deux clubs du même pays si possible.
void _tirerPoules(Monde m, CoupeEurope c, Random r) {
  if (c.restants.length < 16) return; // trop peu d'équipes : élimination directe
  final l = [...c.restants]..sort((a, b) => m.forceReelle(b).compareTo(m.forceReelle(a)));
  final g = [for (var i = 0; i < 4; i++) <int>[]];
  String pays(int e) => m.clubs[m.equipes[e].club].pays;
  for (var chapeau = 0; chapeau < 4; chapeau++) {
    final pot = l.sublist(chapeau * 4, chapeau * 4 + 4)..shuffle(r);
    for (final e in pot) {
      final libres = [for (var i = 0; i < 4; i++) if (g[i].length == chapeau) i];
      final ok = libres.where((i) => !g[i].any((x) => pays(x) == pays(e))).toList();
      g[(ok.isNotEmpty ? ok : libres).first].add(e);
    }
  }
  c.groupes.addAll(g);
}

// Qualifiés pour la saison suivante.
void qualifierEurope(Monde m, Random r) {
  final cl = _classementsElite(m, r);
  final c1 = <int>[], c2 = <int>[];
  for (final pays in ['FRA', 'GER', 'ESP']) {
    final l = cl[pays] ?? [];
    c1.addAll(l.take(3));
    c2.addAll(l.skip(3).take(3));
  }
  final autres = cl.entries.where((e) => !['FRA', 'GER', 'ESP'].contains(e.key)).toList()
    ..sort((a, b) => m.equipes[b.value.first].force.compareTo(m.equipes[a.value.first].force));
  for (final e in autres) {
    if (c1.length < 16) {
      c1.add(e.value.first);
      if (e.value.length > 1) c2.add(e.value[1]);
    } else {
      c2.addAll(e.value.take(2));
    }
  }
  m.europe
    ..clear()
    ..add(CoupeEurope(nomsCoupesEurope[0], c1.take(16).toList()))
    ..add(CoupeEurope(nomsCoupesEurope[1], c2.take(16).toList()));
  for (final c in m.europe) {
    _tirerPoules(m, c, r);
  }
  final moi = m.monEquipe;
  for (final c in m.europe) {
    if (c.restants.contains(moi)) {
      final gi = c.groupes.indexWhere((g) => g.contains(moi));
      m.message('Qualifiés pour la ${c.nom} !',
          'Votre club disputera la ${c.nom} cette saison.'
          '${gi >= 0 ? ' Poule ${lettresPoules[gi]} : ${c.groupes[gi].where((e) => e != moi).map(m.nomEquipe).join(', ')}.' : ''}');
    }
  }
}

// Nombre de dates restantes pour cette coupe.
int _datesRestantes(CoupeEurope c) {
  if (c.enPoules) return (6 - c.etape) + 5; // poules, puis quarts et demies (aller-retour) et finale
  var n = 0, reste = c.restants.length;
  var retour = c.retour;
  while (reste > 2) {
    n += retour ? 1 : 2;
    retour = false;
    reste = (reste + 1) ~/ 2;
  }
  if (reste == 2) n += 1;
  return n;
}

List<int> semainesEurope(Monde m, int indexCoupe) {
  final c = m.europe[indexCoupe];
  if (c.dates.isEmpty) {
    final besoin = max(1, _datesRestantes(c));
    final debut = max(1, m.semaine);
    final n = max(debut + 1, m.nbJournees);
    for (var k = 0; k < besoin; k++) {
      c.dates.add(min(n, debut + ((k + 1) * (n - debut) / (besoin + 1)).round() + indexCoupe));
    }
  }
  return c.dates;
}

String nomTourEurope(int restants) => restants <= 2
    ? 'finale'
    : restants <= 4
        ? 'demi-finale'
        : restants <= 8
            ? 'quart de finale'
            : 'huitième de finale';

Match? _dernier; // mon dernier match, pour la séance de jets de 7 m

// Un match de coupe d'Europe : détaillé si mon équipe joue, rapide sinon.
(int, int) _jouer(Monde m, int d, int e, Random r, {bool neutre = false}) {
  if (d == m.monEquipe || e == m.monEquipe) {
    final match = _dernier = matchDeCoupe(m, d, e, r, neutre: neutre);
    enregistrerMatch(m, match, r);
    return (match.scoreA, match.scoreB);
  }
  return Monde.scoreRapide(m.forceReelle(d), m.forceReelle(e), r);
}

// Classement d'une poule : (équipe, points, différence, buts marqués, matchs joués).
List<(int, int, int, int, int)> classementPouleEurope(CoupeEurope c, int gi) {
  final g = c.groupes[gi];
  final pts = {for (final e in g) e: 0}, diff = {for (final e in g) e: 0}, bp = {for (final e in g) e: 0};
  final mj = {for (final e in g) e: 0};
  for (final j in c.matchsGroupes) {
    for (final x in j.where((x) => g.contains(x.dom) && x.jouee)) {
      final a = x.bd!, b = x.be!;
      pts[x.dom] = pts[x.dom]! + (a > b ? 2 : a == b ? 1 : 0);
      pts[x.ext] = pts[x.ext]! + (b > a ? 2 : a == b ? 1 : 0);
      diff[x.dom] = diff[x.dom]! + a - b;
      diff[x.ext] = diff[x.ext]! + b - a;
      bp[x.dom] = bp[x.dom]! + a;
      bp[x.ext] = bp[x.ext]! + b;
      mj[x.dom] = mj[x.dom]! + 1;
      mj[x.ext] = mj[x.ext]! + 1;
    }
  }
  final l = [for (final e in g) (e, pts[e]!, diff[e]!, bp[e]!, mj[e]!)];
  l.sort((a, b) => b.$2 != a.$2 ? b.$2 - a.$2 : b.$3 != a.$3 ? b.$3 - a.$3 : b.$4 - a.$4);
  return l;
}

const _ordreJournees = [
  [0, 1, 2, 3], [0, 2, 1, 3], [0, 3, 1, 2],
];

// Les matchs de la journée de poules [k] (0 à 5), dans l'ordre des poules.
List<Rencontre> rencontresPoules(CoupeEurope c, int k) {
  final o = _ordreJournees[k % 3];
  return [
    for (final g in c.groupes)
      for (final (x, y) in [(o[0], o[1]), (o[2], o[3])]) k < 3 ? Rencontre(g[x], g[y]) : Rencontre(g[y], g[x]),
  ];
}

void _journeePoules(Monde m, CoupeEurope c, int ic, Random r) {
  final k = c.etape;
  final o = _ordreJournees[k % 3];
  final matchs = <Rencontre>[];
  for (var gi = 0; gi < c.groupes.length; gi++) {
    final g = c.groupes[gi];
    for (final (x, y) in [(o[0], o[1]), (o[2], o[3])]) {
      final d = k < 3 ? g[x] : g[y], e = k < 3 ? g[y] : g[x];
      final (bd, be) = _jouer(m, d, e, r);
      final rc = Rencontre(d, e, bd, be);
      matchs.add(rc);
      if (rc.concerne(m.monEquipe)) {
        final pour = d == m.monEquipe ? bd : be, contre = d == m.monEquipe ? be : bd;
        if (pour > contre) m.monClub.solde += ic == 0 ? 15000 : 6000;
        m.message('${c.nom} (poule ${lettresPoules[gi]}, journée ${k + 1})',
            '${m.nomEquipe(d)} $bd - $be ${m.nomEquipe(e)}.');
      }
    }
  }
  c.matchsGroupes.add(matchs);
  if (k == 5) {
    // Les deux premiers de chaque poule passent : A1-B2, B1-A2, C1-D2, D1-C2.
    final cl = [for (var gi = 0; gi < c.groupes.length; gi++) classementPouleEurope(c, gi)];
    final q = <int>[];
    for (var gi = 0; gi + 1 < cl.length; gi += 2) {
      q.addAll([cl[gi][0].$1, cl[gi + 1][1].$1, cl[gi + 1][0].$1, cl[gi][1].$1]);
    }
    c.restants = q;
    final moi = m.monEquipe;
    if (c.groupes.any((g) => g.contains(moi))) {
      if (q.contains(moi)) {
        m.monClub.solde += ic == 0 ? 60000 : 25000;
        m.monClub.reputation = min(100, m.monClub.reputation + 2);
        m.message('${c.nom} : qualifiés pour les quarts !', 'Votre équipe sort de sa poule. Adversaire en quart : '
            '${m.nomEquipe(q[q.indexOf(moi).isEven ? q.indexOf(moi) + 1 : q.indexOf(moi) - 1])} (aller-retour).');
      } else {
        m.message('${c.nom} : éliminés en poule', 'L\'aventure européenne s\'arrête après la phase de poules.');
      }
    }
  }
}

void _mancheEliminatoire(Monde m, CoupeEurope c, int ic, Random r) {
  final moi = m.monEquipe;
  final l = c.restants;
  final nomTour = nomTourEurope(l.length);
  if (l.length == 2) {
    // Finale sur terrain neutre.
    final d = l[0], e = l[1];
    final (bd, be) = _jouer(m, d, e, r, neutre: true);
    var g = bd > be ? d : bd < be ? e : -1;
    var recit = 'jets de 7 m';
    if (g < 0 && (d == moi || e == moi)) {
      final (a, texte) = seance7(m, _dernier!, r);
      g = a ? d : e;
      recit = texte;
    }
    if (g < 0) g = r.nextDouble() < 0.5 + (m.forceReelle(d) - m.forceReelle(e)) * 0.04 ? d : e;
    c.tours.add([Rencontre(d, e, bd, be)]);
    c.tour++;
    c.restants = [g];
    if (d == moi || e == moi) {
      m.message('${c.nom} (finale) : ${g == moi ? 'VICTOIRE !' : 'défaite'}',
          '${m.nomEquipe(d)} $bd - $be ${m.nomEquipe(e)}${bd == be ? ' ($recit)' : ''}.');
    }
    m.message(c.nom, '${m.nomEquipe(g)} remporte la ${c.nom} !');
    m.historique.add('${m.saison}-${m.saison + 1} : ${c.nom} remportée par ${m.nomEquipe(g)}');
    if (g == moi) {
      m.monClub.solde += ic == 0 ? 200000 : 80000;
      m.monClub.palmares.add('${m.saison}-${m.saison + 1} : vainqueur de la ${c.nom}');
      m.reputationCoach = min(100, m.reputationCoach + 15);
    }
    return;
  }
  if (!c.retour) {
    // Match aller.
    final matchs = <Rencontre>[];
    for (var k = 0; k + 1 < l.length; k += 2) {
      final (bd, be) = _jouer(m, l[k], l[k + 1], r);
      final rc = Rencontre(l[k], l[k + 1], bd, be);
      matchs.add(rc);
      if (rc.concerne(moi)) {
        m.message('${c.nom} ($nomTour aller)', '${m.nomEquipe(rc.dom)} $bd - $be ${m.nomEquipe(rc.ext)}. Tout se jouera au retour.');
      }
    }
    c.tours.add(matchs);
    c.retour = true;
    return;
  }
  // Match retour : on additionne les deux scores.
  final aller = c.tours.last;
  final matchs = <Rencontre>[];
  final qualifies = <int>[];
  for (final a in aller) {
    final (bd, be) = _jouer(m, a.ext, a.dom, r);
    final rc = Rencontre(a.ext, a.dom, bd, be);
    matchs.add(rc);
    final totDom = a.bd! + be, totExt = a.be! + bd; // équipe qui recevait à l'aller / l'autre
    var g = totDom > totExt ? a.dom : totDom < totExt ? a.ext : -1;
    final sept = g < 0;
    var recit = 'décision aux jets de 7 m';
    if (sept && rc.concerne(moi)) {
      final (x, texte) = seance7(m, _dernier!, r);
      g = x ? rc.dom : rc.ext;
      recit = texte;
    } else if (sept) g = r.nextDouble() < 0.5 + (m.forceReelle(a.dom) - m.forceReelle(a.ext)) * 0.04 ? a.dom : a.ext;
    qualifies.add(g);
    if (rc.concerne(moi)) {
      final gagne = g == moi;
      m.message('${c.nom} ($nomTour retour) : ${gagne ? 'qualifiés !' : 'éliminés'}',
          '${m.nomEquipe(rc.dom)} $bd - $be ${m.nomEquipe(rc.ext)} (cumul ${m.nomEquipe(a.dom)} $totDom - $totExt ${m.nomEquipe(a.ext)})'
          '${sept ? ', $recit' : ''}.');
      if (gagne) {
        m.monClub.solde += (ic == 0 ? 60000 : 25000) * (c.tour + 1);
        m.monClub.reputation = min(100, m.monClub.reputation + 2);
      }
    }
  }
  if (l.length.isOdd) qualifies.add(l.last);
  c.tours.add(matchs);
  c.tour++;
  c.retour = false;
  c.restants = qualifies;
}

// Une seule date d'une coupe (plusieurs peuvent tomber la même semaine si la saison est courte).
void etapeEurope(Monde m, int i, Random r) {
  final c = m.europe[i];
  if (c.enPoules) {
    _journeePoules(m, c, i, r);
  } else {
    _mancheEliminatoire(m, c, i, r);
  }
  c.etape++;
}
