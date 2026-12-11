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
import 'package:sept_de_depart/ecrans/demi_terrains.dart';
import 'package:sept_de_depart/ecrans/bilan_histoire.dart';
import 'package:sept_de_depart/ecrans/bureau.dart';
import 'package:sept_de_depart/ecrans/ecran_match.dart';
import 'package:sept_de_depart/ecrans/edition.dart';
import 'package:sept_de_depart/ecrans/equipe_match.dart';
import 'package:sept_de_depart/ecrans/fiche_club.dart';
import 'package:sept_de_depart/ecrans/fiche_joueur.dart';
import 'package:sept_de_depart/etat.dart';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/departs.dart';
import 'package:sept_de_depart/modele/extras.dart';
import 'package:sept_de_depart/modele/joueur.dart';
import 'package:sept_de_depart/modele/vie.dart';
import 'package:sept_de_depart/theme.dart';

void main() {
  final dossier = Platform.environment['CAPTURES'];
  setUpAll(() async {
    // Comme sur un téléphone : un dossier où le jeu peut enregistrer la partie pendant l'essai.
    final dossier = Directory.systemTemp.createTempSync('sept-essai');
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (appel) async => dossier.path);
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
      t.view.padding = nom == 'debout' ? const FakeViewPadding(top: 30, bottom: 16) : const FakeViewPadding(left: 30, top: 24, right: 48);
      addTearDown(t.view.reset);
      final cle = GlobalKey();
      final erreurs = <String>[];
      Future<void> photo(String ecran) async {
        Object? ex;
        while ((ex = t.takeException()) != null) {
          erreurs.add('$ecran : ${ex.toString().split('\n').first}');
        }
        // Pas de liste qui défile dans une autre liste : on ne pourrait pas atteindre le bas.
        for (final e in find.byType(Scrollable).evaluate()) {
          if ((e.widget as Scrollable).axisDirection != AxisDirection.down) continue;
          if (e.findAncestorWidgetOfExactType<EditableText>() != null) continue;
          if (Scrollable.maybeOf(e, axis: Axis.vertical) != null) erreurs.add('$ecran : défilements imbriqués');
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
        if (i == 0) {
          // Avec le doigt au milieu de l'écran, on arrive jusqu'au dernier message.
          final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
          for (var k = 0; k < 40; k++) {
            await t.dragFrom(Offset(taille.width * 0.6, taille.height * 0.7), Offset(0, -taille.height * 0.5));
            await t.pump(const Duration(milliseconds: 300));
          }
          await t.pump(const Duration(seconds: 1));
          expect(t.state<ScrollableState>(page).position.extentAfter, 0);
          expect(find.text(Jeu.monde!.messages.take(60).last.titre).hitTestable(), findsWidgets);
          await photo('accueilbas');
        }
        if (i == 1) {
          await t.tap(find.text('Stats'));
          await t.pump();
          await photo('stats');
          await t.tap(find.text('Général'));
          await t.pump();
        }
        if (i == 2) {
          // Les deux demi-terrains : on choisit qui défend à une place (panneau qui monte du bas).
          final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
          await t.scrollUntilVisible(find.byType(DemiTerrains), 150, scrollable: page);
          await t.ensureVisible(find.byType(DemiTerrains));
          await t.pump();
          await photo('terrains');
          final bouclier = find.descendant(of: find.byType(SegmentedButton<bool>), matching: find.byIcon(Icons.shield));
          if (bouclier.evaluate().isNotEmpty) {
            await t.tap(bouclier);
            await t.pump();
          }
          await t.ensureVisible(find.descendant(of: find.byType(DemiTerrains), matching: find.textContaining('Centre')).first);
          await t.pump();
          await t.tap(find.descendant(of: find.byType(DemiTerrains), matching: find.textContaining('Centre')).first);
          await t.pump();
          await t.pump(const Duration(milliseconds: 600));
          await t.pump();
          await photo('choix-defenseur');
          await t.ensureVisible(find.textContaining('Faire entrer').first);
          await t.pump();
          await t.tap(find.textContaining('Faire entrer').first);
          await t.pump(const Duration(milliseconds: 600));
          expect(Jeu.monde!.monClub.rotationsAuto, isFalse);
          expect(Jeu.monde!.monClub.rotations, isNotEmpty);
          await photo('rotations');
        }
        if (i == 7) {
          // Le nom d'un club ouvre sa fiche ; un joueur de ce club ouvre la sienne.
          final mo = Jeu.monde!;
          final autre = mo.classement(mo.pouleDe(mo.monEquipe)).firstWhere((l) => l.equipe != mo.monEquipe).equipe;
          await t.tap(find.text(mo.nomEquipe(autre)).first);
          await t.pump();
          await t.pump(const Duration(milliseconds: 600));
          expect(find.byType(FicheClub), findsOneWidget);
          await photo('club');
          await t.pageBack();
          await t.pump();
          await t.pump(const Duration(milliseconds: 600));
        }
        if (i == 3) {
          final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
          await t.scrollUntilVisible(find.text('Équilibrée'), 100, scrollable: page);
          await t.ensureVisible(find.text('Physique').last);
          await t.pump();
          await t.tap(find.text('Physique').last);
          await t.pump();
          await photo('collectif');
          await t.scrollUntilVisible(find.text('Individuel'), -100, scrollable: page);
          await t.ensureVisible(find.text('Individuel'));
          await t.pump();
          await t.tap(find.text('Individuel'));
          await t.pump();
          await t.scrollUntilVisible(find.text('Programmes conseillés pour tous'), 150, scrollable: page);
          await t.ensureVisible(find.text('Programmes conseillés pour tous'));
          await t.pump();
          await t.tap(find.text('Programmes conseillés pour tous'));
          await t.pump();
          await photo('individuel');
          expect(Jeu.monde!.monClub.seances.length, 3);
          expect(Jeu.monde!.monClub.programmes.length, Jeu.monde!.effectifDe(Jeu.monde!.moi).length);
        }
        if (i == 6) {
          final liste = find.descendant(of: find.byType(Recrutement), matching: find.byType(Scrollable)).first;
          await t.scrollUntilVisible(find.text('Chercher'), 150, scrollable: liste);
          await t.ensureVisible(find.text('Chercher'));
          await t.pump();
          // Le recruteur part en mission.
          await t.scrollUntilVisible(find.text('Envoyer'), -100, scrollable: liste);
          await t.ensureVisible(find.text('Envoyer'));
          await t.pump();
          await t.tap(find.text('Envoyer'));
          await t.pump(const Duration(milliseconds: 500));
          await photo('mission');
          await t.tap(find.text('Annuler'));
          await t.pump(const Duration(milliseconds: 500));
          await t.scrollUntilVisible(find.text('Chercher'), 150, scrollable: liste);
          await t.ensureVisible(find.text('Chercher'));
          await t.pump();
          await t.tap(find.text('Chercher'));
          await t.pump();
          await t.scrollUntilVisible(find.text('Km'), 100, scrollable: liste);
          await t.ensureVisible(find.text('Km'));
          await t.pump();
          await photo('recherche');
        }
      }
      final m = Jeu.monde!;
      // Trêve et stage : la date reste entière, le bilan s'affiche.
      final prepa = m.prepa;
      m
        ..prepa = 0
        ..treve = 2
        ..stageFait = false
        ..monClub.solde = 5000;
      await t.pumpWidget(appli(const Bureau()));
      await photo('treve');
      final date = find.textContaining(' · trêve').first;
      final bord = t.getRect(date).right;
      expect(bord, lessThan(t.getRect(find.byIcon(Icons.screen_rotation)).left));
      expect(t.renderObject<RenderParagraph>(find.descendant(of: date, matching: find.byType(RichText))).getMaxIntrinsicWidth(99),
          lessThanOrEqualTo(t.getSize(date).width + 0.5));
      await t.ensureVisible(find.text('Stage intensif'));
      await t.pump();
      await t.tap(find.text('Stage intensif'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await photo('stage');
      await t.tap(find.text('Cohésion').last);
      await t.pump();
      // Le bilan s'ouvre une fois la partie enregistrée.
      for (var i = 0; i < 50 && find.text('Bilan du stage').evaluate().isEmpty; i++) {
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
        await t.pump(const Duration(milliseconds: 50));
      }
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Bilan du stage'), findsOneWidget);
      await photo('stagebilan');
      expect(m.treve, 0);
      // Départs annoncés, match de coupe à diriger, bilan et histoire du club.
      final eff = m.effectifDe(m.moi);
      m.departs
        ..clear()
        ..add(Depart(eff[0].id, RaisonDepart.tempsDeJeu))
        ..add(Depart(eff[1].id, RaisonDepart.mutation, echeance: m.semaine + 3));
      final avantCoupe = m.coupe!.tour, restants = m.coupe!.restants, tours = semainesCoupe(m, nbToursCoupe(nouvelleCoupe(m).restants.length));
      final semaine = m.semaine;
      m.coupe!
        ..tour = 1
        ..tirage = null
        ..restants = nouvelleCoupe(m).restants.where((e) => m.niveauDe(e) >= 5).take(7).toList();
      if (!m.coupe!.restants.contains(m.monEquipe)) m.coupe!.restants.add(m.monEquipe);
      if (m.coupe!.restants.length.isOdd) m.coupe!.restants.removeAt(0);
      m
        ..semaine = tours[1]
        ..coupesEnAttente = true;
      await t.pumpWidget(appli(const Bureau()));
      await photo('coupe');
      expect(find.text('Match de coupe'), findsOneWidget);
      final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
      await t.scrollUntilVisible(find.text('Promettre du temps de jeu'), 100, scrollable: page);
      await t.pump();
      await photo('departs');
      await t.scrollUntilVisible(find.text('Résultat direct'), -100, scrollable: page);
      await t.ensureVisible(find.text('Résultat direct'));
      await t.pump();
      await t.tap(find.text('Résultat direct'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await photo('coupebilan');
      expect(m.coupesEnAttente, isFalse);
      expect(m.coupe!.tour, 2);
      m.coupe!
        ..tour = avantCoupe
        ..restants = restants;
      m.semaine = semaine;
      m.departs.clear();
      await t.pumpWidget(appli(const EcranBilan()));
      await photo('bilan');
      await t.pumpWidget(appli(const EcranHistoire()));
      await photo('histoire');
      m.prepa = prepa;
      m.monClub.tireurs7 = [for (final j in m.effectifDe(m.moi).where((j) => j.poste != Poste.gb).take(3)) (j.id, 2)];
      m.monClub.gardiens7 = [for (final j in m.effectifDe(m.moi).where((j) => j.poste == Poste.gb).take(2)) (j.id, 1)];
      await t.pumpWidget(appli(FicheJoueur(m.effectifDe(m.moi).first)));
      await photo('fiche');
      // Temps de jeu réglé depuis la fiche : titulaire, relais, puis échange des rôles.
      final club = m.monClub..titulaires.clear()..partage.clear();
      for (final j in m.effectifDe(m.moi)) {
        j.blessure = null;
        j.forme = 100;
      }
      final ailiers = m.effectifDe(m.moi).where((j) => j.poste == Poste.aig && j.disponible).toList();
      final un = campDe(m, m.moi).terrain[Poste.aig]!, deux = ailiers.firstWhere((j) => j != un);
      Future<void> toucher(Finder f) async {
        await t.ensureVisible(f);
        await t.pump();
        await t.tap(f);
        await t.pump(const Duration(milliseconds: 400));
      }

      await t.pumpWidget(appli(FicheJoueur(deux)));
      await toucher(find.text('40 %'));
      expect(club.partage[Poste.aig], (deux.id, 60));
      expect(club.titulaires, contains(un.id));
      await photo('temps1');
      await toucher(find.text('Titulaire à son poste'));
      expect(club.titulaires, [deux.id]);
      expect(club.partage[Poste.aig], (un.id, 60));
      await toucher(find.text('70 %'));
      expect(club.partage[Poste.aig], (un.id, 70));
      expect(campDe(m, m.moi).partage[Poste.aig], (deux, un, 0.7));
      await photo('temps2');
      await toucher(find.text('Auto'));
      expect(club.partage, isEmpty);
      await toucher(find.text('Titulaire à son poste'));
      expect(club.titulaires, isEmpty);
      // Rien ne doit passer sous la barre de navigation ou la caméra.
      await t.scrollUntilVisible(find.text('Endurance'), 150, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(find.text('Endurance'));
      await t.pump();
      await photo('fiche2');
      final marge = MediaQueryData.fromView(t.view).padding;
      final zone = t.getRect(find.ancestor(of: find.text('Physique'), matching: find.byType(Card)).first);
      expect(zone.right, lessThanOrEqualTo(taille.width - marge.right));
      await t.pumpWidget(appli(EditionJoueur(deux)));
      await t.scrollUntilVisible(find.text('Niveau à son poste : '), 300, scrollable: find.byType(Scrollable).first);
      await t.pump();
      await photo('edition');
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
      await toucher(find.text('Équipe'));
      await t.pump(const Duration(milliseconds: 400));
      await photo('equipe0');
      for (final l in t.stateList<ScrollableState>(find.descendant(of: find.byType(EquipeMatch), matching: find.byType(Scrollable)))) {
        expect(l.position.maxScrollExtent, lessThan(0.5), reason: 'écran Équipe sans défilement');
      }
      final sort = match.a.terrain[Poste.aig]!;
      final entre = match.a.feuille.firstWhere((j) => j.poste == Poste.aig && j != sort && match.indisponible(j) == null);
      await toucher(find.text('Jets de 7 m'));
      await t.pump(const Duration(milliseconds: 400));
      await photo('sept');
      await t.pageBack();
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      await toucher(find.text(sort.court).last);
      await photo('equipe');
      await toucher(find.text('Féliciter'));
      expect(match.peutParler(sort), isFalse);
      await toucher(find.text(entre.court).last);
      expect(match.a.enAttente.length, 1);
      await photo('equipe2');
      // Le match continue pendant que l'écran est ouvert, et le changement finit par se faire.
      for (var i = 0; i < 900 && match.a.enAttente.isNotEmpty; i++) {
        await t.pump(const Duration(milliseconds: 90));
      }
      expect(match.a.enAttente, isEmpty);
      expect(match.a.terrain[Poste.aig], entre);
      await toucher(find.text('Retour'));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.textContaining('mort (').first);
      await t.pump();
      await photo('match2');
      await t.tap(find.textContaining('Fin du temps mort'));
      await t.pump();
      await t.tap(find.text('×10'));
      for (var i = 0; i < 4000 && find.text('Reprendre le match').evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 90));
        if (find.textContaining('Valider ').evaluate().isNotEmpty) await t.tap(find.textContaining('Valider '));
      }
      expect(find.text('Causerie de mi-temps'), findsOneWidget);
      await photo('mitemps');
      await t.tap(find.text('Reprendre le match'));
      await t.pump();
      await t.tap(find.textContaining('Résultat'));
      await t.pump();
      await photo('match3');
      await toucher(find.text('Statistiques détaillées'));
      await t.pump(const Duration(milliseconds: 400));
      await photo('statsmatch1');
      await t.tap(find.byType(Tab).at(1));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await photo('statsmatch2');
      expect(erreurs, isEmpty);
    });
  }
}
