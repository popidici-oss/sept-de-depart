// Version 23 : qui défend où, polyvalence de la base arrière, combinaisons fidèles à l'animation,
// retour en -18 ans, sauvegarde des nouveaux réglages.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:sept_de_depart/animation.dart';
import 'package:sept_de_depart/modele/club.dart';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/jeunes.dart';
import 'package:sept_de_depart/modele/monde.dart';
import 'package:sept_de_depart/modele/sauvegarde.dart';
import 'package:sept_de_depart/modele/vie.dart';
import 'package:sept_de_depart/moteur.dart';

void main() {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final l = creerMondeLeger(fixe);
  final eq = l.divisions.firstWhere((d) => d.niveau == 8).poules.first.equipes;
  final m = creerMonde(fixe, l.equipes[eq.first].club, 7);
  final c = m.monClub;

  test('Base arrière : un autre poste sans travail, parfois avec une décote', () {
    var egal = 0, decote = 0;
    for (final j in [for (final x in m.clubs) ...?x.effectif].where((j) => baseArriere.contains(j.poste))) {
      for (final p in baseArriere.where((p) => p != j.poste)) {
        final f = j.familiarite(p);
        expect(f, inInclusiveRange(66, 100));
        expect(j.familiarite(p), f); // toujours la même pour lui
        f == 100 ? egal++ : decote++;
      }
      expect(j.familiarite(Poste.aig), lessThan(50));
    }
    expect(egal, greaterThan(20));
    expect(decote, greaterThan(egal));
  });

  test('Qui défend où : places choisies, rotations, sauvegarde', () {
    final camp0 = campDe(m, m.moi);
    final banc = m.effectifDe(m.moi).where((j) => j.poste != Poste.gb && !camp0.terrain.values.contains(j)).toList();
    c.rotationsAuto = false;
    c.rotations
      ..clear()
      ..[Poste.dc] = banc[0].id;
    // Le pivot défend à gauche, l'arrière gauche (et son remplaçant éventuel) au centre.
    c.placesDef
      ..clear()
      ..[Poste.piv] = PlaceDef.deuxG
      ..[Poste.arg] = PlaceDef.centreD;
    final x = preparerMatch(m, m.monEquipe, eq.firstWhere((e) => e != m.monEquipe), Random(3));
    final a = x.a;
    final defs = a.defenseursDeChamp({});
    final pl = a.placesDefenseurs(defs);
    expect(defs.contains(banc[0]), isTrue);
    expect(defs.contains(a.terrain[Poste.dc]), isFalse);
    expect(pl[banc[0]], PlaceDef.centreG);
    expect(pl[a.terrain[Poste.piv]], PlaceDef.deuxG);
    expect(pl[a.terrain[Poste.arg]], PlaceDef.centreD);
    expect(pl.values.toSet().length, 6);
    // L'animation place bien chacun à sa place.
    final lec = Lecteur(x);
    var vu = 0;
    while (!x.termine && vu < 40) {
      x.reprendre();
      final p = x.suivante()!;
      lec.scenario(p);
      vu++;
    }
    final json = jsonDecode(jsonEncode(c.versJson())) as Map<String, dynamic>;
    final relu = Club(c.idx, c.nom, c.ville, c.ligue, c.comite, c.lat, c.lon, c.graine, c.reputation)..chargerJson(json);
    expect(relu.placesDef, c.placesDef);
    expect(relu.rotations, c.rotations);
    c
      ..rotationsAuto = true
      ..rotations.clear()
      ..placesDef.clear();
  });

  test('Titulaire à un autre poste de la base arrière', () {
    final arg = m.effectifDe(m.moi).firstWhere((j) => j.poste == Poste.arg && j.disponible);
    c.titulaires
      ..clear()
      ..add(arg.id);
    c.postesTitulaires[arg.id] = Poste.ard;
    final camp = campDe(m, m.moi);
    expect(camp.terrain[Poste.ard], arg);
    expect(camp.terrain.values.where((j) => j == arg).length, 1);
    final json = jsonDecode(jsonEncode(c.versJson())) as Map<String, dynamic>;
    expect(json['ptp'], {'${arg.id}': Poste.ard.index});
    c.titulaires.clear();
    c.postesTitulaires.clear();
  });

  test('Une combinaison réussie finit par son tir prévu', () {
    var vus = 0;
    for (var g = 0; g < 30; g++) {
      final x = preparerMatch(m, m.monEquipe, eq.firstWhere((e) => e != m.monEquipe), Random(100 + g));
      while (!x.termine) {
        x.reprendre();
        final p = x.suivante()!;
        if (p.type != TypeAttaque.placee || p.combinaison == Combinaison.libre || p.tireur == null) continue;
        if (!p.texte.contains('bien joué')) continue;
        vus++;
        final camp = x.eq(p.att);
        final poste = camp.terrain.entries.where((e) => e.value == p.tireur).firstOrNull?.key;
        switch (p.combinaison) {
          case Combinaison.decalage:
            expect(p.zone, 'aile', reason: p.texte);
            expect(poste == Poste.aig || poste == Poste.aid, isTrue, reason: p.texte);
          case Combinaison.croisePivot:
            expect(poste, Poste.piv, reason: p.texte);
          case Combinaison.croiseOppose || Combinaison.ecran:
            expect(p.zone, 'loin', reason: p.texte);
          case Combinaison.rentreeAig || Combinaison.rentreeAid:
            expect(poste == Poste.aig || poste == Poste.aid, isTrue, reason: p.texte);
            expect(p.zone, 'pivot', reason: p.texte);
          case Combinaison.rentreeDemi:
            expect(poste, Poste.dc, reason: p.texte);
          case Combinaison.espagnole:
            expect(poste == Poste.aig || poste == Poste.aid, isTrue, reason: p.texte);
          case Combinaison.yago:
            expect(poste, Poste.dc, reason: p.texte);
          case Combinaison.kempa:
            fail('La kempa ne doit plus être jouée : ${p.texte}');
          default:
        }
      }
    }
    expect(vus, greaterThan(20));
  });

  test('Retour en -18 ans et réserve', () {
    completerJeunes(m);
    final j = m.jeunes18.firstWhere((j) => j.age >= 16);
    expect(faireMonter(m, j), isNull);
    expect(m.effectifDe(m.moi), contains(j));
    c.titulaires.add(j.id);
    expect(renvoyerEnJeunes(m, j), isNull);
    expect(m.effectifDe(m.moi), isNot(contains(j)));
    expect(m.jeunes18, contains(j));
    expect(c.titulaires, isNot(contains(j.id)));
    final vieux = m.effectifDe(m.moi).firstWhere((x) => x.age >= 18);
    expect(renvoyerEnJeunes(m, vieux), isNotNull);
    // Un joueur en réserve n'est jamais sur la feuille de l'équipe première.
    vieux.reserve = true;
    expect(feuilleDe(m, m.moi), isNot(contains(vieux)));
    vieux.reserve = false;
  });

  test('Mode édition et nom de club gardés dans la sauvegarde', () {
    expect(m.modeEdition, isFalse);
    m.modeEdition = true;
    final autre = m.clubs.firstWhere((x) => x.idx != m.moi);
    final ancien = autre.nom;
    autre.nom = 'Les Lions du Pilat';
    final m2 = depuisJson(fixe, jsonDecode(jsonEncode(versJsonComplet(m))) as Map<String, dynamic>);
    expect(m2.modeEdition, isTrue);
    expect(m2.clubs[autre.idx].nom, 'Les Lions du Pilat');
    autre.nom = ancien;
    m.modeEdition = false;
  });
}
