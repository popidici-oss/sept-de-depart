// Le calendrier d'un club engagé partout : chaque match joué en coupe y figure, à la bonne semaine.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:sept_de_depart/modele/calendrier.dart';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/monde.dart';
import 'package:sept_de_depart/modele/vie.dart';

void main() {
  test('Domicile et extérieur alternent', () {
    for (var n = 4; n <= 18; n++) {
      final j = Monde.calendrier([for (var i = 0; i < n; i++) i], Random(n));
      for (var e = 0; e < n; e++) {
        final dom = [for (final t in j) for (final r in t) if (r.concerne(e)) r.dom == e];
        expect(dom.length, 2 * (n - 1));
        expect(dom.where((d) => d).length, n - 1);
        var serie = 1, pire = 1;
        for (var i = 1; i < dom.length; i++) {
          serie = dom[i] == dom[i - 1] ? serie + 1 : 1;
          pire = max(pire, serie);
        }
        expect(pire, lessThanOrEqualTo(3), reason: '$n équipes, équipe $e : $dom');
      }
    }
  });

  test('Championnat, Coupe de France et Europe', () {
    final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
    final leger = creerMondeLeger(fixe);
    final p = creerMonde(fixe, leger.equipes[leger.divisions.first.poules.first.equipes.first].club, 7);
    final europeen = p.europe.first.restants.firstWhere((e) => p.clubs[p.equipes[e].club].pays == 'FRA');
    final m = creerMonde(fixe, p.equipes[europeen].club, 7);
    final r = Random(3);
    final moi = m.monEquipe;
    var vusEurope = 0;
    while (!m.saisonFinie) {
      final avant = monCalendrier(m);
      semaineSuivante(m, r);
      final apres = monCalendrier(m);
      // Un adversaire annoncé est bien celui qu'on rencontre.
      for (final x in avant.where((x) => x.semaine == m.semaine && x.r != null && !x.r!.jouee)) {
        expect(apres.any((y) => y.semaine == x.semaine && y.competition == x.competition && y.r!.jouee &&
            y.r!.dom == x.r!.dom && y.r!.ext == x.r!.ext), isTrue, reason: '${x.tour} semaine ${x.semaine}');
        if (x.competition == Competition.europe) vusEurope++;
      }
      for (final y in apres) {
        expect(y.r?.jouee ?? false, y.semaine <= m.semaine, reason: '${y.competition} ${y.tour} ${y.semaine}/${m.semaine}');
      }
    }
    final l = monCalendrier(m);
    final coupe = m.coupe!.tours.expand((t) => t).where((x) => x.concerne(moi)).length;
    expect(l.where((x) => x.competition == Competition.coupe).length, coupe);
    expect(vusEurope, greaterThanOrEqualTo(6));
    // ignore: avoid_print
    print([for (final x in l.where((x) => x.competition != Competition.championnat)) '${x.semaine} ${x.tour} ${x.r!.bd}-${x.r!.be}']);
  });
}
