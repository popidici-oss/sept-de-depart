// Les écrans à la taille d'un Galaxy S25, debout et couché : rien ne doit déborder.
// Avec CAPTURES=dossier, enregistre aussi une image de chaque écran.
import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sept_de_depart/ecrans/bureau.dart';
import 'package:sept_de_depart/ecrans/ecran_match.dart';
import 'package:sept_de_depart/ecrans/fiche_joueur.dart';
import 'package:sept_de_depart/etat.dart';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/vie.dart';
import 'package:sept_de_depart/theme.dart';

void main() {
  final dossier = Platform.environment['CAPTURES'];
  setUpAll(() async {
    final racine = Platform.environment['FLUTTER_ROOT'];
    for (final (famille, fichier) in [('Roboto', 'Roboto-Regular.ttf'), ('MaterialIcons', 'MaterialIcons-Regular.otf')]) {
      final f = File('$racine/bin/cache/artifacts/material_fonts/$fichier');
      if (f.existsSync()) {
        await (FontLoader(famille)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())))).load();
      }
    }
    final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
    final m0 = creerMondeLeger(fixe);
    final e = m0.divisions.firstWhere((d) => d.niveau == 8).poules.first.equipes.first;
    Jeu.monde = creerMonde(fixe, m0.equipes[e].club, 7);
    final r = Random(3);
    for (var i = 0; i < 9; i++) {
      semaineSuivante(Jeu.monde!, r);
    }
  });

  for (final (nom, taille) in [('debout', const Size(360, 780)), ('couche', const Size(780, 360))]) {
    testWidgets('Téléphone $nom', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = taille;
      t.view.padding = nom == 'debout' ? const FakeViewPadding(top: 30, bottom: 16) : const FakeViewPadding(left: 30, top: 24);
      addTearDown(t.view.reset);
      final cle = GlobalKey();
      final erreurs = <String>[];
      Future<void> photo(String ecran) async {
        Object? ex;
        while ((ex = t.takeException()) != null) {
          erreurs.add('$ecran : ${ex.toString().split('\n').first}');
        }
        if (dossier == null) return;
        await t.runAsync(() async {
          final im = await (cle.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
          final o = await im.toByteData(format: ui.ImageByteFormat.png);
          File('$dossier/$nom-$ecran.png').writeAsBytesSync(o!.buffer.asUint8List());
        });
      }

      Widget appli(Widget w) => RepaintBoundary(
          key: cle,
          child: MaterialApp(
              key: UniqueKey(),
              debugShowCheckedModeBanner: false,
              theme: themeJeu(TargetPlatform.android),
              builder: echelleJeu,
              home: w));

      await t.pumpWidget(appli(const Bureau()));
      for (final (i, icone) in [
        Icons.home, Icons.groups, Icons.sports, Icons.fitness_center, Icons.badge, Icons.account_balance,
        Icons.person_search, Icons.leaderboard, Icons.calendar_month, Icons.campaign,
      ].indexed) {
        final f = nom == 'debout'
            ? find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(icone))
            : find.byIcon(icone);
        await t.ensureVisible(f.first);
        await t.pump();
        await t.tap(f.first);
        await t.pump(const Duration(milliseconds: 600));
        await photo('bureau$i');
        if (i == 6) {
          await t.ensureVisible(find.text('Chercher'));
          await t.pump();
          await t.tap(find.text('Chercher'));
          await t.pump();
          await t.ensureVisible(find.text('Km').first);
          await t.pump();
          await photo('recherche');
        }
      }
      final m = Jeu.monde!;
      await t.pumpWidget(appli(FicheJoueur(m.effectifDe(m.moi).first)));
      await photo('fiche');
      final poule = m.divisions.expand((d) => d.poules).firstWhere((p) => p.equipes.contains(m.monEquipe));
      final match = preparerMatch(m, m.monEquipe, poule.equipes.firstWhere((e) => e != m.monEquipe), Random(4));
      await t.pumpWidget(appli(EcranMatch(match, 0, m.monClub.tactique)));
      await t.pump();
      await photo('match0');
      await t.tap(find.textContaining('Pas de causerie'));
      for (var i = 0; i < 100; i++) {
        await t.pump(const Duration(milliseconds: 90));
      }
      await photo('match1');
      await t.tap(find.textContaining('mort (').first);
      await t.pump();
      await photo('match2');
      await t.tap(find.textContaining('Fin du temps mort'));
      await t.pump();
      await t.tap(find.textContaining('Résultat'));
      await t.pump();
      await photo('match3');
      expect(erreurs, isEmpty);
    });
  }
}
