// Version 20 : dates, coupes dirigées, départs annoncés, bilan, histoire du club.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:sept_de_depart/modele/bilan.dart';
import 'package:sept_de_depart/modele/calendrier.dart';
import 'package:sept_de_depart/modele/club.dart';
import 'package:sept_de_depart/modele/coupes.dart';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/dates.dart';
import 'package:sept_de_depart/modele/departs.dart';
import 'package:sept_de_depart/modele/joueur.dart';
import 'package:sept_de_depart/modele/memoire.dart';
import 'package:sept_de_depart/modele/monde.dart';
import 'package:sept_de_depart/modele/sauvegarde.dart';
import 'package:sept_de_depart/modele/vie.dart';

void main() {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final l = creerMondeLeger(fixe);
  int club(int niv) => l.equipes[l.divisions.firstWhere((d) => d.niveau == niv && d.poules.isNotEmpty).poules.first.equipes.first].club;
  Monde relire(Monde m) => depuisJson(fixe, jsonDecode(jsonEncode(versJsonComplet(m))));

  test('Dates', () {
    for (final niv in [1, 2, 3, 5, 8, 10, 12]) {
      final m = creerMonde(fixe, club(niv), 7);
      for (var an = 0; an < 8; an++) {
        m.saison = 2026 + an;
        final n = m.pouleDe(m.monEquipe).journees.length;
        for (var s = 1; s < m.nbJournees; s++) {
          final a = dateSemaine(m, s), b = dateSemaine(m, s + 1);
          expect(a.weekday, DateTime.saturday);
          expect(s < n ? b.isAfter(a) : !b.isBefore(a), isTrue, reason: 'niveau $niv, $s');
          expect(a.isAfter(DateTime.utc(m.saison, 12, 20)) && a.isBefore(DateTime.utc(m.saison + 1, 1, 8)), isFalse, reason: 'match à Noël');
        }
        expect(dateSemaine(m, m.nbJournees).isBefore(DateTime.utc(m.saison + 1, 7, 1)), isTrue);
        if (an == 0) {
          // ignore: avoid_print
          print('Niveau $niv, $n journées : ${dateLongue(dateSemaine(m, 1))} -> ${dateLongue(dateSemaine(m, n))} ; ${[for (final t in trevesDe(m)) '${t.nom} ${dateCourte(dateSemaine(m, t.apres))}']}');
        }
      }
    }
  });

  test('Coupes dirigées, avec sauvegarde au milieu', () {
    final p = creerMonde(fixe, club(1), 7);
    final europeen = p.europe.first.restants.firstWhere((e) => p.clubs[p.equipes[e].club].pays == 'FRA');
    var m = creerMonde(fixe, p.equipes[europeen].club, 7);
    final r = Random(3);
    var diriges = 0, coupe = 0;
    while (!m.saisonFinie || m.coupesEnAttente) {
      if (!m.coupesEnAttente) {
        semaineSuivante(m, r, dirigerCoupes: true);
        continue;
      }
      final x = monMatchDeCoupe(m, r)!;
      m = relire(m);
      final y = monMatchDeCoupe(m, r)!;
      expect((y.r.dom, y.r.ext, y.nom), (x.r.dom, x.r.ext, x.nom)); // le tirage est gardé
      final match = preparerMatch(m, y.r.dom, y.r.ext, r, neutre: y.neutre)..simuler();
      avancerCoupes(m, r, dirige: match, arret: true);
      expect(
          monCalendrier(m).any((z) => z.semaine <= m.semaine && z.competition == y.competition && z.r != null && z.r!.jouee &&
              z.r!.dom == y.r.dom && z.r!.ext == y.r.ext && z.r!.bd == match.scoreA && z.r!.be == match.scoreB),
          isTrue,
          reason: y.nom);
      diriges++;
      if (y.competition == Competition.coupe) coupe++;
    }
    expect(diriges, greaterThanOrEqualTo(7));
    // ignore: avoid_print
    print('$diriges matchs de coupe dirigés, dont $coupe en Coupe de France');
    expect(m.coupe!.restants.length, 1);
    final match = preparerMatch(m, m.monEquipe, m.pouleDe(m.monEquipe).equipes.firstWhere((e) => e != m.monEquipe), r)..simuler();
    final (_, recit) = seance7(m, match, r);
    // ignore: avoid_print
    print(recit);
    final (a, b) = (int.parse(RegExp(r' (\d+) - ').firstMatch(recit)![1]!), int.parse(RegExp(r' - (\d+) ').firstMatch(recit)![1]!));
    expect(a, isNot(b));
  });

  test('Départs : personne ne part sans avoir prévenu', () {
    var partis = 0, alertes = 0;
    for (var g = 0; g < 4; g++) {
      var m = creerMonde(fixe, club(8), 7);
      final r = Random(g);
      for (var s = 0; s < 2; s++) {
        m.confiance = 60;
        final prevenus = <int>{};
        final debut = {for (final j in m.effectifDe(m.moi)) j.id: j};
        while (!m.saisonFinie) {
          semaineSuivante(m, r);
          prevenus.addAll(m.departs.map((d) => d.joueur));
        }
        alertes += prevenus.length;
        finDeSaison(m, r);
        expect(m.departs, isEmpty);
        final restent = {for (final j in m.effectifDe(m.moi)) j.id};
        for (final j in debut.values.where((j) => !restent.contains(j.id))) {
          partis++;
          expect(prevenus.contains(j.id) || j.age >= 33, isTrue, reason: '${j.complet} ${j.age}');
        }
      }
    }
    // ignore: avoid_print
    print('8 saisons : $alertes alertes, $partis départs (retraites comprises)');
  });

  test('Retenir un joueur', () {
    final m = creerMonde(fixe, club(8), 7), r = Random(1);
    semaineSuivante(m, r);
    final eff = m.effectifDe(m.moi);
    for (final j in eff) {
      j.age = 25;
    }
    final [a, b, c, d, ...] = eff;
    m.departs.addAll([
      Depart(a.id, RaisonDepart.demenagement), Depart(b.id, RaisonDepart.tempsDeJeu), Depart(c.id, RaisonDepart.ambition),
      Depart(d.id, RaisonDepart.mutation, echeance: m.semaine + 1),
    ]);
    expect(retenirParTravail(m, m.departs[0], nomMairie), contains('reste'));
    promettreTempsDeJeu(m, m.departs[0]);
    final m2 = relire(m);
    expect(m2.departs.length, 3);
    expect(m2.departs[0].promesse, m.departs[0].promesse);
    expect(promesseTenue(m, m.departs[0], b), isTrue);
    semaineSuivante(m, r);
    expect(eff.contains(d), isFalse);
    m.departs.removeWhere((x) => x.joueur != b.id && x.joueur != c.id);
    b.matchs = 0; // promesse non tenue
    b.blessure = null;
    final lignes = <String>[];
    departsFinDeSaison(m, lignes);
    expect((eff.contains(a), eff.contains(b), eff.contains(c)), (true, false, false));
    expect(lignes.length, 2);
  });

  test('Bilan et histoire', () {
    final m = creerMonde(fixe, club(8), 7), r = Random(1);
    while (!bilanDisponible(m)) {
      semaineSuivante(m, r);
    }
    for (final (t, x) in bilanMiSaison(m)) {
      // ignore: avoid_print
      print('$t\n  ${x.join('\n  ')}');
    }
    while (!m.saisonFinie) {
      semaineSuivante(m, r);
    }
    final buts = {for (final j in m.effectifDe(m.moi)) j.id: (j.matchs, j.buts)};
    finDeSaison(m, r);
    final mem = relire(m).monClub.memoire;
    for (final e in buts.entries.where((e) => e.value.$1 > 0)) {
      expect((mem.joueurs[e.key]!.matchs, mem.joueurs[e.key]!.buts), e.value);
    }
    // ignore: avoid_print
    print('${mem.records}\n${mem.saisons}');
    expect(mem.records.keys, containsAll([recordButs, recordArrets, recordSaison]));
    expect(mem.saisons.length, 1);
    // Une partie d'avant la v20 s'ouvre et repart des joueurs présents.
    final s = jsonDecode(jsonEncode(versJsonComplet(m))) as Map<String, dynamic>;
    s..remove('tdp')..remove('dep')..remove('cea');
    for (final c in s['clubs']) {
      c.remove('mem');
    }
    s['msg'] = [for (final x in s['msg']) (x as List).take(5).toList()];
    final vieux = depuisJson(fixe, s);
    expect(vieux.monClub.memoire.joueurs, isNotEmpty);
    expect(vieux.messages.first.date, isNull);
  });
}
