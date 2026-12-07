// Choix du club, téléphone couché et clavier ouvert : rien ne déborde, la liste défile.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sept_de_depart/main.dart';
import 'package:sept_de_depart/theme.dart';

void main() {
  testWidgets('Choix du club', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(780, 360);
    t.view.viewInsets = const FakeViewPadding(bottom: 190);
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await t.pumpWidget(MaterialApp(theme: themeJeu(TargetPlatform.android), builder: echelleJeu, home: const ChoixClub()));
      for (var i = 0; i < 100 && find.byType(TextField).evaluate().isEmpty; i++) {
        await Future.delayed(const Duration(milliseconds: 100));
        await t.pump();
      }
    });
    expect(t.takeException(), isNull);
    await t.drag(find.byType(CustomScrollView), const Offset(0, -250));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(ListTile).hitTestable(), findsWidgets);
    expect(t.takeException(), isNull);
  });
}
