// Trêves et stages intensifs.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:sept_de_depart/modele/calendrier.dart';
import 'package:sept_de_depart/modele/club.dart';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/monde.dart';
import 'package:sept_de_depart/modele/sauvegarde.dart';
import 'package:sept_de_depart/modele/vie.dart';

void main() {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final l = creerMondeLeger(fixe);
  final moi = l.equipes[l.divisions.firstWhere((d) => d.niveau == 8).poules.first.equipes.first].club;

  // Une saison : points gagnés, blessés en stage, forme après la trêve, solde.
  (int, int, double, double) saison(String? theme, int graine) {
    final m = creerMonde(fixe, moi, 7), r = Random(graine);
    var stages = 0;
    var forme = 0.0;
    m.monClub.solde = 100000;
    final avant = {for (final j in m.effectifDe(moi)) j: j.a.fold(0, (a, b) => a + b)};
    void essayer() {
      if (theme == null || !peutFaireStage(m)) return;
      final prepa = m.prepa, semaine = m.semaine, solde = m.monClub.solde, treve = m.treve;
      final seances = [...m.monClub.seances];
      expect(stageIntensif(m, theme, r), contains('Coût'));
      expect(m.monClub.seances, seances);
      if (treve > 0) {
        expect((m.treve, m.semaine), (0, semaine));
        expect(m.monClub.solde, solde - coutStage(8));
        forme += m.effectifDe(moi).where((j) => j.disponible).map((j) => j.forme).reduce((a, b) => a + b) /
            m.effectifDe(moi).where((j) => j.disponible).length;
        stages++;
      } else if (prepa > 0) {
        expect(m.prepa, prepa - 2);
      } else {
        expect(m.semaine, semaine + 2);
      }
      expect(peutFaireStage(m), isFalse); // un seul par creux
    }

    essayer();
    while (m.prepa > 0) {
      semainePreparation(m, r);
    }
    var treves = 0;
    while (!m.saisonFinie) {
      final t = m.treve;
      semaineSuivante(m, r);
      expect(t > 0 && m.treve > 0, isFalse);
      if (m.treve > 0) treves++;
      essayer();
    }
    expect(treves, trevesDe(m).length);
    final gagnes = avant.entries.fold(0, (s, e) => s + e.key.a.fold<int>(0, (a, b) => a + b) - e.value);
    return (gagnes, stages, stages == 0 ? 0 : forme / stages, m.monClub.solde);
  }

  test('Une saison avec et sans stages', () {
    for (final t in [null, ...themesStage.keys]) {
      final x = saison(t, 5);
      // ignore: avoid_print
      print('${t ?? 'sans stage'} : $x');
      if (t != null) expect(x.$3, greaterThan(80));
    }
  });

  test('Pas de stage sans creux, argent nécessaire, sauvegarde', () {
    final m = creerMonde(fixe, moi, 7), r = Random(1);
    m.monClub.solde = 0;
    expect(stageIntensif(m, 'Physique', r), contains('ne peut pas payer'));
    m.prepa = 0;
    semaineSuivante(m, r);
    expect(peutFaireStage(m), isFalse);
    while (m.treve == 0) {
      semaineSuivante(m, r);
    }
    final Monde relu = depuisJson(fixe, jsonDecode(jsonEncode(versJsonComplet(m))));
    expect(relu.treve, m.treve);
    expect(treveEnCours(relu)!.nom, contains('Toussaint'));
  });
}
