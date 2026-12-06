// Coupes d'Europe (noms inventés) : les meilleurs clubs de France, d'Allemagne, d'Espagne et
// les champions des autres pays. Matchs à élimination directe, répartis sur la saison.
import 'dart:math';
import 'monde.dart';
import 'vie.dart';
import '../moteur.dart' show Match;

class CoupeEurope {
  final String nom;
  List<int> restants; // équipes qualifiées
  int tour = 0;
  final List<List<Rencontre>> tours = [];
  CoupeEurope(this.nom, this.restants);
  Map<String, dynamic> versJson() => {
        'n': nom, 'r': restants, 't': tour,
        'h': [for (final t in tours) [for (final x in t) x.versJson()]],
      };
  static CoupeEurope depuisJson(Map<String, dynamic> j) => CoupeEurope(j['n'], List<int>.from(j['r']))
    ..tour = j['t']
    ..tours.addAll([
      for (final t in j['h']) [for (final x in t) Rencontre(x[0], x[1], x[2], x[3])]
    ]);
}

const nomsCoupesEurope = ['Coupe d\'Europe des clubs champions', 'Coupe d\'Europe des clubs'];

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
  final moi = m.monEquipe;
  for (final c in m.europe) {
    if (c.restants.contains(moi)) {
      m.message('Qualifiés pour la ${c.nom} !', 'Votre club disputera la ${c.nom} cette saison.');
    }
  }
}

List<int> semainesEurope(Monde m, int indexCoupe) {
  final n = m.nbJournees;
  return [for (var i = 0; i < 4; i++) max(2, ((i + 1) * n / 5).round() + indexCoupe)];
}

String _nomTourEurope(int restants) => restants <= 2
    ? 'finale'
    : restants <= 4
        ? 'demi-finale'
        : restants <= 8
            ? 'quart de finale'
            : 'huitième de finale';

void toursEurope(Monde m, Random r) {
  for (var i = 0; i < m.europe.length; i++) {
    final c = m.europe[i];
    if (c.restants.length < 2) continue;
    final semaines = semainesEurope(m, i);
    if (c.tour >= semaines.length || semaines[c.tour] != m.semaine) continue;
    final l = [...c.restants]..shuffle(r);
    final qualifies = <int>[];
    if (l.length.isOdd) qualifies.add(l.removeLast());
    final matchs = <Rencontre>[];
    final nomTour = _nomTourEurope(c.restants.length);
    for (var k = 0; k + 1 < l.length; k += 2) {
      final d = l[k], e = l[k + 1];
      final rc = Rencontre(d, e);
      int bd, be;
      if (rc.concerne(m.monEquipe)) {
        final match = Match(campDeEquipe(m, d), campDeEquipe(m, e), r)..simuler();
        enregistrerMatch(m, match, r);
        bd = match.scoreA;
        be = match.scoreB;
      } else {
        (bd, be) = Monde.scoreRapide(m.forceReelle(d), m.forceReelle(e), r);
      }
      rc.bd = bd;
      rc.be = be;
      var g = bd > be ? d : bd < be ? e : -1;
      if (g < 0) g = r.nextDouble() < 0.5 + (m.forceReelle(d) - m.forceReelle(e)) * 0.04 ? d : e;
      qualifies.add(g);
      matchs.add(rc);
      if (rc.concerne(m.monEquipe)) {
        final gagne = g == m.monEquipe;
        m.message('${c.nom} ($nomTour) : ${gagne ? 'qualifiés !' : 'éliminés'}',
            '${m.nomEquipe(d)} $bd - $be ${m.nomEquipe(e)}${bd == be ? ' (tirs au but)' : ''}.');
        if (gagne) {
          m.monClub.solde += (i == 0 ? 60000 : 25000) * (c.tour + 1);
          m.monClub.reputation = min(100, m.monClub.reputation + 2);
        }
      }
    }
    c.tours.add(matchs);
    c.restants = qualifies;
    c.tour++;
    if (qualifies.length == 1) {
      final v = qualifies.first;
      m.message(c.nom, '${m.nomEquipe(v)} remporte la ${c.nom} !');
      m.historique.add('${m.saison}-${m.saison + 1} : ${c.nom} remportée par ${m.nomEquipe(v)}');
      if (v == m.monEquipe) {
        m.monClub.palmares.add('${m.saison}-${m.saison + 1} : vainqueur de la ${c.nom}');
        m.reputationCoach = min(100, m.reputationCoach + 15);
      }
    }
  }
}
