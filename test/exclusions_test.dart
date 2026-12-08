// Exclusions : changement avec un exclu, poste laissé vide, défense à 5 ; combinaisons ; sauvegarde.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/vie.dart';
import 'package:sept_de_depart/moteur.dart';

void main() {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final l = creerMondeLeger(fixe);
  final eq = l.divisions.firstWhere((d) => d.niveau == 8).poules.first.equipes;
  final m = creerMonde(fixe, l.equipes[eq.first].club, 7);
  Poste? poste(Camp c, Joueur j) => c.terrain.entries.where((e) => e.value == j).firstOrNull?.key;

  test('Le remplaçant choisi entre à la place de l\'exclu, à la fin des 2 minutes', () {
    var faits = 0, vides = 0;
    for (var g = 0; g < 200; g++) {
      final x = preparerMatch(m, eq[0], eq[1 + g % 9], Random(g));
      x.a.tactique.posteVide = PosteVide.sonPoste;
      Joueur? exclu, choisi;
      while (!x.termine) {
        x.reprendre();
        final p = x.suivante()!;
        if (exclu == null && p.exclu != null && x.a.feuille.contains(p.exclu) && p.exclu!.poste != Poste.def && x.estExclu(p.exclu!)) {
          exclu = p.exclu!;
          final banc = x.a.feuille.where((j) => poste(x.a, j) == null && j.poste != Poste.gb && x.indisponible(j) == null && !x.a.enDefense.containsValue(j)).toList();
          if (banc.isEmpty || poste(x.a, exclu) == null) break;
          choisi = banc.first;
          if (g.isOdd) {
            // Un partenaire prend son poste : c'est le sien qui reste vide.
            final y = x.a.champ.firstWhere((j) => j != exclu && x.indisponible(j) == null);
            final pe = poste(x.a, exclu), py = poste(x.a, y);
            expect(x.changer(0, exclu, y), contains('poste vide'));
            expect((poste(x.a, y), poste(x.a, exclu)), (pe, py));
            vides++;
          }
          expect(x.changer(0, exclu, choisi), contains('entrera à la place'));
          expect(poste(x.a, choisi), isNull);
        } else if (choisi != null && !x.estExclu(exclu!)) {
          break;
        }
        if (choisi != null && x.estExclu(exclu!)) expect(p.terrainA.contains(choisi) && !x.blesses.any(x.a.feuille.contains), isFalse);
      }
      if (choisi == null || x.estExclu(exclu!) || x.blesses.isNotEmpty || x.termine) continue;
      expect(poste(x.a, choisi), isNotNull);
      faits++;
    }
    expect(faits, greaterThan(60));
    expect(vides, greaterThan(30));
  });

  test('Poste vide : consigne respectée, sept places toujours cohérentes', () {
    final choixStaff = <Poste, int>{};
    var ailierManquant = 0, ailierExclu = 0;
    for (var g = 0; g < 300; g++) {
      final x = preparerMatch(m, eq[0], eq[1 + g % 9], Random(g));
      x.a.tactique.posteVide = PosteVide.piv;
      var choix = g.isEven; // une fois sur deux, on choisit aussi celui qui entrera ensuite
      final vus = <Joueur>{};
      while (!x.termine) {
        x.reprendre();
        final p = x.suivante()!;
        for (final (c, t) in [(x.a, p.terrainA), (x.b, p.terrainB)]) {
          expect(c.terrain.values.toSet().length, c.terrain.length);
          expect(t.where((j) => !p.absents.contains(j)).length, 7 - p.absents.where(c.feuille.contains).length);
        }
        if (choix && p.exclu != null && x.a.feuille.contains(p.exclu) && x.estExclu(p.exclu!)) {
          choix = false;
          final z = x.a.feuille.where((j) => poste(x.a, j) == null && j.poste != Poste.gb && x.indisponible(j) == null).firstOrNull;
          if (z != null) expect(x.changer(0, p.exclu!, z), isNotNull);
        }
        if (p.type == TypeAttaque.contreAttaque) continue;
        final absA = p.absents.where(x.a.feuille.contains).toList();
        if (absA.length == 1 && x.a.feuille.fold(0, (s, j) => s + x.stats[j]!.exclusions) == 1 && x.estExclu(absA.first) && x.blesses.isEmpty) expect(poste(x.a, absA.first), Poste.piv);
        for (final j in p.absents.where(x.b.feuille.contains)) {
          if (!x.estExclu(j) || !vus.add(j)) continue;
          final q = poste(x.b, j)!;
          choixStaff[q] = (choixStaff[q] ?? 0) + 1;
          if (j.poste == Poste.aid) {
            ailierExclu++;
            if (q == Poste.aid) ailierManquant++;
          }
        }
      }
    }
    // ignore: avoid_print
    print('Postes vides choisis par le staff : $choixStaff ; ailier droit exclu $ailierExclu fois, joué sans lui $ailierManquant fois');
    expect(ailierManquant, greaterThan(0));
    expect(ailierManquant, lessThan(ailierExclu / 2));
  });

  test('Combinaison annoncée, et réglages gardés dans la sauvegarde', () {
    final x = preparerMatch(m, eq[0], eq[1], Random(3));
    x.a.annoncee = Combinaison.croiseOppose;
    Possession p;
    do {
      p = x.suivante()!;
    } while (p.att != 0 || p.type == TypeAttaque.contreAttaque);
    expect(p.combinaison, Combinaison.croiseOppose);
    final t = Tactique()
      ..posteVide = PosteVide.aid
      ..defense5 = Defense5.d41
      ..enSuperiorite = Combinaison.decalage
      ..combinaisons = {Combinaison.ecran: 3};
    final u = Tactique.depuisJson(jsonDecode(jsonEncode(t.versJson())));
    expect(u.versJson(), t.versJson());
    expect(Tactique.depuisJson([0, 1, 2, 0, 1]).posteVide, PosteVide.staff); // ancienne partie
  });
}
