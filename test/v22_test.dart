// Version 22 : cellule de recrutement, -18 ans de tous les clubs, pépites, tempéraments, sauvegarde.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:sept_de_depart/modele/cellule.dart';
import 'package:sept_de_depart/modele/club.dart';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/jeunes.dart';
import 'package:sept_de_depart/modele/joueur.dart';
import 'package:sept_de_depart/modele/monde.dart';
import 'package:sept_de_depart/modele/sauvegarde.dart';
import 'package:sept_de_depart/modele/transferts.dart';
import 'package:sept_de_depart/modele/vie.dart';

void main() {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final l = creerMondeLeger(fixe);
  Monde monde(int niveau) => creerMonde(fixe, l.equipes[l.divisions.firstWhere((d) => d.niveau == niveau && d.pays == 'FRA').poules.first.equipes.firstWhere((e) => l.equipes[e].numero == 1)].club, 7);
  Monde relire(Monde m) => depuisJson(fixe, jsonDecode(jsonEncode(versJsonComplet(m))));

  test('Recherche : seulement ce que je connais', () {
    final m = monde(9);
    final poule = m.pouleDe(m.monEquipe).equipes.map((e) => m.equipes[e].club).toSet();
    for (final (_, c) in rechercher(m)) {
      if (c != null) expect(poule.contains(c.idx) || m.niveauClub(c.idx) <= 2, isTrue);
    }
  });

  test('Mission : observation, rapport, joueurs repérés, sauvegarde', () {
    for (final niv in [12, 9, 5, 2]) {
      final m = monde(niv), r = Random(3), a = m.cellule.recruteurs.single;
      m.monClub.solde = 1e6;
      final zones = zonesPossibles(m);
      expect(zones.any((z) => z == 'PESP'), niv <= 5);
      expect(zones.any((z) => z == 'PISL'), niv <= 2);
      if (niv <= 2) m.cellule.analyste = candidatsCellule(m, analyste: true).first;
      expect(partirEnMission(m, a, niv == 5 ? 'PESP' : zones.first, dureeMax(niv)), isNull);
      expect(m.monClub.solde, lessThan(1e6));
      expect(partirEnMission(m, a, zones.first, 1), isNotNull);
      for (var s = 0; s < dureeMax(niv); s++) {
        expect(a.libre, isFalse);
        avancerCellule(m, r);
      }
      expect(a.libre, niv <= 2); // avec un analyste, il repart aussitôt
      final m2 = relire(m);
      expect(jsonEncode(m2.cellule.versJson()), jsonEncode(m.cellule.versJson()));
      for (var s = 0; s < 10; s++) {
        avancerCellule(m, r);
      }
      expect(a.libre, isTrue);
      expect(m.messages.first.titre, startsWith('Rapport de'));
      final n = joueursReperes(m).length;
      expect(n, greaterThan(0));
      viderApercus();
      expect(joueursReperes(relire(m)).length, n); // ils sont toujours là au prochain lancement
    }
  });

  test('-18 ans dans tous les clubs, les mêmes d\'une fois à l\'autre', () {
    final m = monde(9), m2 = relire(m);
    var pepites = 0;
    final ids = <int>{};
    for (final c in m.clubs) {
      final j = jeunesDe(m, c);
      expect(j.length, 9);
      expect(j.every((x) => x.age >= 15 && x.age <= 17), isTrue);
      ids.addAll(j.map((x) => x.id));
      if (c.idx != m.moi) pepites += j.where((x) => x.potentiel >= avenirPro && m.niveauClub(c.idx) >= 6).length;
    }
    expect(ids.length, m.clubs.length * 9);
    for (final c in m.clubs.take(200)) {
      expect(jeunesDe(m2, c).map((j) => '${j.id} ${j.complet} ${j.a}').toList(), jeunesDe(m, c).map((j) => '${j.id} ${j.complet} ${j.a}').toList());
    }
    // ignore: avoid_print
    print('$pepites pépites chez les -18 ans des clubs régionaux et départementaux (${m.clubs.length} clubs)');
    expect(pepites, greaterThan(0));
  });

  test('Pépite : presque impossible à retenir en bas, plus facile en montant', () {
    final restent = <int, int>{};
    for (final niv in [12, 7, 3]) {
      final m = monde(niv);
      for (var g = 0; g < 400; g++) {
        final r = Random(g), j = m.jeunes18.first..potentiel = 16;
        m.sollicitations.clear();
        m.proteges.clear();
        final s = Sollicitation(j.id, 0, 4);
        m.sollicitations.add(s);
        retenirPepite(m, s, r);
        if (m.proteges.contains(j.id)) restent[niv] = (restent[niv] ?? 0) + 1;
      }
    }
    // ignore: avoid_print
    print('Pépites retenues sur 400 : $restent');
    expect(restent[12] ?? 0, lessThan(50));
    expect(restent[7]!, greaterThan(restent[12] ?? 0));
    expect(restent[3]!, greaterThan(restent[7]!));
  });

  test('Plusieurs saisons, jeunes, tempéraments', () {
    var m = monde(9);
    final r = Random(1);
    for (var s = 0; s < 4; s++) {
      for (final j in m.effectifDe(m.moi).take(6)) {
        m.monClub.programmes[j.id] = Programme.mental;
      }
      while (m.prepa > 0) {
        semainePreparation(m, r);
      }
      while (!m.saisonFinie) {
        semaineSuivante(m, r);
      }
      finDeSaison(m, r);
      m = relire(m);
      expect(m.jeunes18.length, inInclusiveRange(5, 12));
      expect(m.jeunes18.every((j) => j.age < 18), isTrue);
      expect(faireMonter(m, m.jeunes18.firstWhere((j) => j.age >= 16)), isNull);
      final ids = [...m.jeunes18, ...m.effectifDe(m.moi)].map((j) => j.id).toList();
      expect(ids.toSet().length, ids.length);
    }
    final changes = m.messages.where((x) => x.titre.endsWith('a changé')).toList();
    // ignore: avoid_print
    print('${changes.length} tempéraments changés en 4 saisons : ${changes.take(3).map((x) => x.texte).toList()}');
    expect(m.effectifDe(m.moi).any((j) => j.saisonsCoach >= 3), isTrue);
  });
}
