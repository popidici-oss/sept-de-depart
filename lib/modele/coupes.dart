// Mes matchs de coupe (Coupe de France, Europe) se dirigent comme les autres : après la journée
// de championnat, les coupes de la semaine attendent que je joue mon match.
import 'dart:math';
import '../moteur.dart' show Match, Camp;
import 'calendrier.dart';
import 'europe.dart';
import 'extras.dart';
import 'joueur.dart';
import 'monde.dart';
import 'vie.dart';

class MatchCoupe {
  final Competition competition;
  final String nom;
  final Rencontre r;
  final bool neutre;
  const MatchCoupe(this.competition, this.nom, this.r, {this.neutre = false});
}

// Mon match, dirigé sur le terrain, utilisé par la prochaine étape de coupe (sinon il est simulé).
Match? _dirige;
Match matchDeCoupe(Monde m, int dom, int ext, Random r, {bool neutre = false}) {
  final x = _dirige ?? (preparerMatch(m, dom, ext, r, neutre: neutre)..simuler());
  _dirige = null;
  return x;
}

bool _coupeDue(Monde m) {
  final c = m.coupe;
  if (c == null || c.restants.length < 2) return false;
  final s = semainesCoupe(m, nbToursCoupe(nouvelleCoupe(m).restants.length));
  return c.tour < s.length && s[c.tour] == m.semaine;
}

int _europeDue(Monde m) {
  for (var i = 0; i < m.europe.length; i++) {
    final c = m.europe[i], dates = semainesEurope(m, i);
    if (c.restants.length >= 2 && c.etape < dates.length && dates[c.etape] <= m.semaine) return i;
  }
  return -1;
}

// Mon match dans la prochaine étape de coupe de la semaine (null : je n'y joue pas).
MatchCoupe? monMatchDeCoupe(Monde m, Random r) {
  final moi = m.monEquipe;
  if (_coupeDue(m)) {
    final c = m.coupe!;
    final x = rencontresCoupe(m, r).where((x) => x.concerne(moi)).firstOrNull;
    return x == null ? null : MatchCoupe(Competition.coupe, 'Coupe de France, ${nomTour(c.restants.length, c.tour)}', x);
  }
  final i = _europeDue(m);
  if (i < 0) return null;
  final c = m.europe[i], l = c.restants;
  MatchCoupe? mien(Iterable<Rencontre> matchs, String tour, {bool neutre = false}) {
    final x = matchs.where((x) => x.concerne(moi)).firstOrNull;
    return x == null ? null : MatchCoupe(Competition.europe, '${c.nom}, $tour', x, neutre: neutre);
  }

  if (c.enPoules) return mien(rencontresPoules(c, c.etape), 'poule, journée ${c.etape + 1}');
  if (l.length == 2) return mien([Rencontre(l[0], l[1])], 'finale', neutre: true);
  final tour = nomTourEurope(l.length);
  return c.retour
      ? mien([for (final a in c.tours.last) Rencontre(a.ext, a.dom)], '$tour retour')
      : mien([for (var k = 0; k + 1 < l.length; k += 2) Rencontre(l[k], l[k + 1])], '$tour aller');
}

// Joue les coupes de la semaine. [arret] : s'arrête avant mon match pour que je le dirige.
void avancerCoupes(Monde m, Random r, {Match? dirige, bool arret = false}) {
  _dirige = dirige;
  var premier = dirige != null;
  while (_coupeDue(m) || _europeDue(m) >= 0) {
    if (arret && !premier && monMatchDeCoupe(m, r) != null) {
      m.coupesEnAttente = true;
      return;
    }
    premier = false;
    if (_coupeDue(m)) {
      tourDeCoupe(m, r);
    } else {
      etapeEurope(m, _europeDue(m), r);
    }
  }
  _dirige = null;
  m.coupesEnAttente = false;
}

// Mon match de coupe, simulé d'un coup ; les autres coupes de la semaine attendent.
void simulerMaCoupe(Monde m, Random r) {
  final x = monMatchDeCoupe(m, r);
  if (x == null) return avancerCoupes(m, r, arret: true);
  avancerCoupes(m, r, dirige: preparerMatch(m, x.r.dom, x.r.ext, r, neutre: x.neutre)..simuler(), arret: true);
}

// Séance de jets de 7 m : cinq tireurs chacun, puis mort subite. (première équipe gagnante ?, récit)
(bool, String) seance7(Monde m, Match match, Random r) {
  List<Joueur> tireurs(Camp c) {
    final l = c.feuille.where((j) => j.poste != Poste.gb && match.indisponible(j) == null).toList()
      ..sort((a, b) => b.v(Attr.septMetres).compareTo(a.v(Attr.septMetres)));
    final club = m.monClub;
    if (!(club.effectif?.any(c.feuille.contains) ?? false)) return l;
    final choisis = [for (final t in club.tireurs7) ...l.where((j) => j.id == t.$1)];
    return [...choisis, ...l.where((j) => !choisis.contains(j))];
  }

  Joueur? gardien(Camp c) => (c.feuille.where((j) => j.poste == Poste.gb && match.indisponible(j) == null).toList()
        ..sort((a, b) => b.gardien.compareTo(a.gardien)))
      .firstOrNull;
  final ta = tireurs(match.a), tb = tireurs(match.b);
  final ga = gardien(match.a), gb = gardien(match.b);
  bool tir(List<Joueur> l, int i, Joueur? g) {
    if (l.isEmpty) return false;
    final t = l[i % l.length];
    return r.nextDouble() < (0.72 + (t.v(Attr.septMetres) - (g?.gardien ?? 1)) * 0.015).clamp(0.45, 0.93);
  }

  var a = 0, b = 0;
  final rates = <String>[];
  for (var i = 0; i < 60; i++) {
    if (tir(ta, i, gb)) {
      a++;
    } else if (ta.isNotEmpty) {
      rates.add(ta[i % ta.length].court);
    }
    if (i < 5 && (a > b + 5 - i || b > a + 4 - i)) break;
    if (tir(tb, i, ga)) {
      b++;
    } else if (tb.isNotEmpty) {
      rates.add(tb[i % tb.length].court);
    }
    if (i < 4 ? (a > b + 4 - i || b > a + 4 - i) : a != b) break;
  }
  final gagneA = a == b ? r.nextBool() : a > b;
  return (gagneA, 'séance de jets de 7 m : ${match.a.nom} $a - $b ${match.b.nom}${rates.isEmpty ? '' : ', manqués par ${rates.join(', ')}'}');
}
