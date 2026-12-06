// Statistiques détaillées : cohérentes avec les scores, conservées dans la sauvegarde.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/joueur.dart';
import 'package:sept_de_depart/modele/vie.dart';
import 'package:sept_de_depart/moteur.dart';

void main() {
  test('Statistiques', () {
    final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
    final l = creerMondeLeger(fixe);
    final eq = l.divisions.firstWhere((d) => d.niveau == 3).poules.first.equipes;
    final m = creerMonde(fixe, l.equipes[eq.first].club, 7);
    final t = StatsDetail();
    var note = 0.0, nb = 0;
    for (var g = 0; g < 200; g++) {
      final x = preparerMatch(m, eq[g % 6], eq[6 + g % 5], Random(g))..simuler();
      for (final (c, score) in [(x.a, x.scoreA), (x.b, x.scoreB)]) {
        final s = c.feuille.fold(StatsDetail(), (s, j) => s..ajouter(detailDuMatch(x, j)));
        expect(s.buts, score);
        expect(s.passes, lessThanOrEqualTo(s.buts - s.septBut));
        expect(s.minutes, inInclusiveRange(380, 424));
        t.ajouter(s);
        for (final j in c.feuille.where((j) => x.stats[j]!.minutes > 10)) {
          note += x.stats[j]!.note(j);
          nb++;
        }
      }
    }
    String par(int v) => (v / 400).toStringAsFixed(1);
    // ignore: avoid_print
    print('Par équipe et par match : ${par(t.buts)} buts sur ${par(t.tirs)} tirs, ${par(t.passes)} passes décisives, '
        '${par(t.pertes)} pertes, ${par(t.interceptions)} interceptions, ${par(t.contres)} contres, ${par(t.arrets)} arrêts ; note ${(note / nb).toStringAsFixed(2)}');
    final j = m.monClub.effectif!.first..detail = t;
    final copie = jsonDecode(jsonEncode(j.versJson())) as Map<String, dynamic>;
    expect(Joueur.depuisJson(copie).detail.v, t.v);
    expect(Joueur.depuisJson(copie..remove('sd')).detail.matchs, 0); // ancienne partie
  });
}
