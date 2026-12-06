// L'entraînement : chaque choix a un effet, sans déséquilibrer la progression, et se sauvegarde.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:sept_de_depart/modele/club.dart';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/joueur.dart';
import 'package:sept_de_depart/modele/monde.dart';
import 'package:sept_de_depart/modele/sauvegarde.dart';
import 'package:sept_de_depart/modele/vie.dart';

void main() {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final l = creerMondeLeger(fixe);
  final moi = l.equipes[l.divisions.firstWhere((d) => d.niveau == 8).poules.first.equipes.first].club;
  Monde monde() => creerMonde(fixe, moi, 7);

  // Points de caractéristiques gagnés par l'effectif en 30 semaines.
  double gain(void Function(Club) regler, [List<Attr>? vises]) {
    final m = monde();
    final c = m.monClub;
    regler(c);
    double total() => c.effectif!.fold(0.0, (s, j) => s + (vises ?? Attr.values).fold(0.0, (t, a) => t + j.a[a.index] + j.progresFins[a.index]));
    final avant = total();
    entrainer(c, Random(1), semaines: 30);
    return total() - avant;
  }

  test('Effets et équilibre', () {
    final base = gain((c) {});
    for (final e in semainesTypes.entries) {
      final g = gain((c) => c.seances = e.value.take(3).toList());
      // ignore: avoid_print
      print('${e.key} : ${(g / base * 100).round()} % de la progression équilibrée');
      expect(g / base, lessThan(1.25));
    }
    for (final s in Seance.values.where((s) => attrsTheme[s]!.isNotEmpty)) {
      expect(gain((c) => c.seances = [s], attrsTheme[s]), greaterThan(gain((c) {}, attrsTheme[s])), reason: '$s');
    }
    for (final p in Programme.values.where((p) => infoProgramme[p]!.$2.isNotEmpty)) {
      final v = infoProgramme[p]!.$2;
      expect(gain((c) => c.programmes.addAll({for (final j in c.effectif!) j.id: p}), v), greaterThan(gain((c) {}, v)), reason: '$p');
    }
  });

  test('Une saison puis la sauvegarde, et une ancienne partie', () async {
    final m = monde();
    m.monClub.seances = semainesTypes['Gros match']!.take(3).toList();
    for (final j in m.monClub.effectif!) {
      m.monClub.programmes[j.id] = programmeConseille(j);
      expect(programmePossible(programmeConseille(j), j), isTrue);
    }
    final r = Random(2);
    while (!m.saisonFinie) {
      semaineSuivante(m, r);
    }
    final s = jsonDecode(jsonEncode(versJsonComplet(m))) as Map<String, dynamic>;
    final m2 = depuisJson(fixe, s);
    expect(m2.monClub.seances, m.monClub.seances);
    expect(m2.monClub.programmes, m.monClub.programmes);
    // Une partie de la version 14 n'a ni séances, ni programmes, ni statistiques détaillées.
    for (final c in s['clubs']) {
      c..remove('se')..remove('pi');
      for (final j in c['eff'] ?? []) {
        j.remove('sd');
      }
    }
    final ancienne = depuisJson(fixe, s);
    expect(ancienne.monClub.semaineType, [m.monClub.theme]);
    finDeSaison(ancienne, r);
    while (!ancienne.saisonFinie) {
      semaineSuivante(ancienne, r);
    }
  });
}
