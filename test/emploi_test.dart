// Un joueur amateur qui habite loin vient si on lui propose un travail (partenaire ou mairie).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sept_de_depart/ecrans/fiche_joueur.dart';
import 'package:sept_de_depart/etat.dart';
import 'package:sept_de_depart/modele/club.dart';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/joueur.dart';
import 'package:sept_de_depart/modele/monde.dart';
import 'package:sept_de_depart/modele/transferts.dart';
import 'package:sept_de_depart/theme.dart';

void main() {
  late Monde m;
  late Joueur loin;
  setUp(() {
    final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
    final m0 = creerMondeLeger(fixe);
    final e = m0.divisions.firstWhere((d) => d.niveau == 8).poules.first.equipes.first;
    m = Jeu.monde = creerMonde(fixe, m0.equipes[e].club, 7);
    m.monClub.sponsors
      ..clear()
      ..add(Sponsor('Garage Martin', 500, m.saison + 2, 2));
    loin = m.effectifDe(m.clubs.firstWhere((c) =>
        c.pays == 'FRA' && m.niveauClub(c.idx) == 8 && distanceKm(c.lat, c.lon, m.monClub.lat, m.monClub.lon) > 300).idx).first
      ..perso = Personnalite.fidele;
  });

  test('places par partenaire, mairie toujours là, ancienne partie relue', () {
    expect(placesEmploi(m), {'Garage Martin': 2, nomMairie: 1});
    final eff = m.monClub.effectif!;
    eff[0].emploi = true; // ancienne partie : employeur inconnu
    expect(placesEmploi(m), {'Garage Martin': 1, nomMairie: 1});
    final relu = Joueur.depuisJson(jsonDecode(jsonEncode(eff[0].versJson())));
    expect(relu.employeur, 'Garage Martin');
    m.monClub.sponsors.removeWhere((s) => s.nom == 'Garage Martin');
    expect(placesEmploi(m), {nomMairie: 1}); // le partenaire parti ne bloque pas la mairie
    expect(evaluer(m, loin, Proposition(5000, 2, null, 5000)).accepte, isFalse);
  });

  for (final (nom, taille) in [('couche', const Size(780, 360)), ('debout', const Size(360, 780))])
  testWidgets('la fenêtre propose le travail, tout visible sur téléphone $nom', (t) async {
    final racine = Platform.environment['FLUTTER_ROOT'];
    await t.runAsync(() async {
      final f = File('$racine/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
      if (f.existsSync()) await (FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())))).load();
    });
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = taille;
    t.view.padding = nom == 'couche' ? const FakeViewPadding(left: 30, top: 24, right: 48) : const FakeViewPadding(top: 30, bottom: 16);
    addTearDown(t.view.reset);
    final cle = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: cle, child: MaterialApp(
        theme: themeJeu(TargetPlatform.android), builder: echelleJeu, home: FicheJoueur(loin))));
    final bouton = find.text('Faire une proposition');
    await t.scrollUntilVisible(bouton, 150, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(bouton);
    await t.pump();
    await t.tap(bouton);
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Mairie').hitTestable(), findsOneWidget);
    expect(find.textContaining('Garage Martin').hitTestable(), findsOneWidget);
    expect(find.textContaining('Trésorerie').hitTestable(), findsOneWidget);
    await t.tap(find.text('Mairie'));
    await t.pump(const Duration(milliseconds: 400));
    final dossier = Platform.environment['CAPTURES'];
    if (dossier != null) {
      await t.runAsync(() async {
        final im = await (cle.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
        File('$dossier/emploi-$nom.png').writeAsBytesSync((await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
    }
    await t.tap(find.text('Envoyer'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Accord !'), findsOneWidget);
    expect(m.monClub.effectif!.contains(loin), isTrue);
    expect(loin.employeur, nomMairie);
    expect(placesEmploi(m), {'Garage Martin': 2});
  });
}
