// Changements imposés et blessures pendant un match suivi en direct.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/joueur.dart';
import 'package:sept_de_depart/modele/vie.dart';

void main() {
  test('Changements et blessures', () {
    final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
    final l = creerMondeLeger(fixe);
    final eq = l.divisions.firstWhere((d) => d.niveau == 8).poules.first.equipes;
    final m = creerMonde(fixe, l.equipes[eq.first].club, 7);
    final adv = eq.firstWhere((e) => e != m.monEquipe);
    var graves = 0, legeres = 0, tenus = 0;
    for (var g = 0; g < 400; g++) {
      for (final e in [m.monEquipe, adv]) {
        for (final j in m.effectifDe(m.equipes[e].club)) {
          j.blessure = null;
          j.forme = 100;
        }
      }
      final x = preparerMatch(m, m.monEquipe, adv, Random(g));
      x.a.manuel = true;
      final sort = x.a.terrain[Poste.piv]!;
      final entre = x.a.feuille.firstWhere((j) => !x.a.terrain.values.contains(j) && j.poste != Poste.gb);
      expect(x.changer(0, sort, entre), contains('remplace'));
      expect(x.changer(0, x.a.gardien, sort), isNull); // pas de joueur de champ dans les buts
      while (!x.termine) {
        x.reprendre();
        x.suivante();
        final t = x.a.terrain.values.toList();
        expect(t.toSet().length, t.length, reason: 'un joueur à deux postes');
        expect(t.any(x.blesses.contains), isFalse);
        final p = x.possessions.last;
        expect(p.terrainA.toSet().length, p.terrainA.length);
        if (p.blesse != null && x.serieuses.contains(p.blesse) && x.a.feuille.contains(p.blesse)) expect(p.posteBlesse, isNotNull);
      }
      if (!x.blesses.contains(entre) && !x.disqualifies.contains(entre)) {
        expect(x.a.terrain[Poste.piv], entre); // le staff n'a pas défait le changement
        tenus++;
      }
      graves += x.blesses.where(x.a.feuille.contains).length;
      legeres += x.touches.length;
      enregistrerMatch(m, x, Random(g));
      for (final j in x.blesses.followedBy(x.touches)) {
        expect(j.blessure!.info.gravite == Gravite.legere, !x.serieuses.contains(j));
      }
    }
    // ignore: avoid_print
    print('400 matchs : $graves blessures graves, $legeres légères, $tenus changements tenus');
    expect(graves, greaterThan(0));
    expect(legeres, greaterThan(0));
  });
}
