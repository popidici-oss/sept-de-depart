// Une blessure grave arrête le match en direct et ouvre le choix du remplaçant.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sept_de_depart/ecrans/ecran_match.dart';
import 'package:sept_de_depart/ecrans/equipe_match.dart';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/vie.dart';
import 'package:sept_de_depart/theme.dart';

void main() {
  testWidgets('Blessure grave', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(780, 360);
    addTearDown(t.view.reset);
    final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
    final l = creerMondeLeger(fixe);
    final eq = l.divisions.firstWhere((d) => d.niveau == 8).poules.first.equipes;
    final m = creerMonde(fixe, l.equipes[eq.first].club, 7);
    final adv = eq.firstWhere((e) => e != m.monEquipe);
    // Cherche un match où l'un de mes joueurs se blesse gravement très tôt.
    var graine = 0;
    for (;; graine++) {
      final x = preparerMatch(m, m.monEquipe, adv, Random(graine))..a.manuel = true;
      for (var i = 0; i < 12; i++) {
        x.suivante();
      }
      if (x.serieuses.any(x.a.feuille.contains)) break;
    }
    final match = preparerMatch(m, m.monEquipe, adv, Random(graine));
    await t.pumpWidget(MaterialApp(theme: themeJeu(), home: EcranMatch(match, 0, m.monClub.tactique)));
    await t.tap(find.textContaining('Pas de causerie'));
    await t.pump();
    await t.tap(find.text('×10'));
    for (var i = 0; i < 400 && find.byType(EquipeMatch).evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Blessure grave'), findsOneWidget);
    final p = match.possessions.lastWhere((p) => p.posteBlesse != null);
    final propose = match.a.terrain[p.posteBlesse]!;
    final nb = match.possessions.length;
    await t.pump(const Duration(seconds: 2));
    expect(match.possessions.length, nb); // le match attend
    final autre = match.a.feuille.firstWhere((j) =>
        !match.a.terrain.values.contains(j) && match.indisponible(j) == null && (j.poste == propose.poste || j.poste.index > 0));
    await t.ensureVisible(find.text(autre.court).last);
    await t.tap(find.text(autre.court).last);
    await t.pump();
    if (autre.poste.index > 0 && propose.poste.index > 0) expect(match.a.terrain[p.posteBlesse], autre);
    await t.tap(find.textContaining('Valider'));
    await t.pump();
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(EquipeMatch), findsNothing);
    expect(match.possessions.length, greaterThan(nb)); // le match a repris
  });
}
