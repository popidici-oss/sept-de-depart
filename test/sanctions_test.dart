// Les sanctions suivent le règlement du handball, sur des centaines de matchs.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:sept_de_depart/animation.dart';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/joueur.dart';
import 'package:sept_de_depart/modele/vie.dart';
import 'package:sept_de_depart/moteur.dart';

void main() {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final l = creerMondeLeger(fixe);

  test('Règlement', () {
    var jaunes = 0, deux = 0, rouges = 0, directs = 0, specialistes = 0, n = 0;
    final fautes = <String, int>{};
    void verifier(bool ok, String regle) {
      if (!ok) fautes[regle] = (fautes[regle] ?? 0) + 1;
    }

    for (final niveau in [3, 8]) {
      final eq = l.divisions.firstWhere((d) => d.niveau == niveau).poules.first.equipes;
      final m = creerMonde(fixe, l.equipes[eq.first].club, 7);
      for (var g = 0; g < 250; g++) {
        final x = preparerMatch(m, eq[g % 6], eq[6 + g % 5], Random(g));
        n++;
        final avant = <Joueur, (int, int)>{};
        final dehors = <Joueur>{};
        while (!x.termine) {
          x.reprendre();
          final p = x.suivante()!;
          for (final (c, t) in [(x.a, p.terrainA), (x.b, p.terrainB)]) {
            final exclus = p.absents.where(c.feuille.contains).length;
            final presents = t.where((j) => !p.absents.contains(j)).toList();
            verifier(presents.length == 7 - exclus, 'une équipe joue en infériorité pendant 2 minutes');
            verifier(!presents.any(dehors.contains), 'un disqualifié ne revient pas');
            verifier(c.feuille.fold(0, (s, j) => s + x.stats[j]!.jaunes) <= 3, '3 cartons jaunes au plus par équipe');
          }
          for (final j in x.stats.keys) {
            final s = x.stats[j]!;
            final (ja, ex) = avant[j] ?? (0, 0);
            verifier(s.jaunes <= 1, 'un seul carton jaune par joueur');
            verifier(!(s.jaunes > ja && ex > 0), 'pas de jaune après une exclusion');
            verifier(s.exclusions <= 3, '3 exclusions au plus');
            if (s.exclusions >= 3) verifier(x.disqualifies.contains(j), 'troisième exclusion : disqualifié');
            if (s.exclusions > ex && j.poste == Poste.def) specialistes++;
            avant[j] = (s.jaunes, s.exclusions);
          }
          dehors.addAll(x.disqualifies);
        }
        jaunes += x.stats.values.fold(0, (s, v) => s + v.jaunes);
        deux += x.stats.values.fold(0, (s, v) => s + v.exclusions);
        rouges += x.disqualifies.length;
        directs += x.disqualifies.where((j) => x.stats[j]!.exclusions < 3).length;
      }
    }
    // ignore: avoid_print
    print('Par match : ${jaunes / n} jaunes, ${deux / n} exclusions, ${rouges / n} rouges (dont ${directs / n} directs) ; '
        '$specialistes exclusions de spécialistes');
    expect(fautes, isEmpty);
    expect(specialistes, greaterThan(0));
  });

  test('Engagement au centre après chaque but', () {
    final eq = l.divisions.firstWhere((d) => d.niveau == 8).poules.first.equipes;
    final m = creerMonde(fixe, l.equipes[eq.first].club, 7);
    final x = preparerMatch(m, eq[0], eq[1], Random(5));
    final lecteur = Lecteur(x);
    var attendus = 0, vus = 0;
    Possession? courante;
    var centre = false, but = true;
    while (!lecteur.fini) {
      if (lecteur.attente) {
        x.reprendre();
        lecteur.attente = false;
      }
      lecteur.avancer(0.05);
      final p = lecteur.possession;
      if (p != courante) {
        if (courante != null && but) {
          attendus++;
          if (centre) vus++;
        }
        but = courante == null || courante.but || courante.finMiTemps;
        courante = p;
        centre = false;
      }
      final j = lecteur.porteur;
      if (p != null && j != null && x.eq(p.att).feuille.contains(j) && (lecteur.pos[j]! - const P(20, 10)).norme < 0.6) centre = true;
    }
    expect(attendus, greaterThan(40));
    expect(vus, attendus);
  });
}
