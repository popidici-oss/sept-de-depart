// Jets de 7 m : listes de tireurs et de gardiens, placement des joueurs, temps arrêté ; discussions ; étoiles.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:sept_de_depart/animation.dart';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/club.dart' show noteDuNiveau;
import 'package:sept_de_depart/modele/vie.dart';
import 'package:sept_de_depart/moteur.dart';

void main() {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final l = creerMondeLeger(fixe);
  final eq = l.divisions.firstWhere((d) => d.niveau == 8).poules.first.equipes;
  final m = creerMonde(fixe, l.equipes[eq.first].club, 7);

  test('Les listes sont suivies', () {
    var jets = 0, duBanc = 0, gardiensEntres = 0, suivants = 0, buts = 0;
    for (var g = 0; g < 200; g++) {
      final x = preparerMatch(m, eq[0], eq[1 + g % 9], Random(g));
      final a = x.a;
      final champ = a.feuille.where((j) => j.poste != Poste.gb).toList();
      final banc = champ.where((j) => !a.terrain.values.contains(j)).toList();
      a.tireurs7 = [(banc.first, 1), (a.terrain[Poste.dc]!, 1), (banc.last, 0)];
      a.gardiens7 = [for (final j in a.feuille.where((j) => j.poste == Poste.gb && j != a.gardien)) (j, 2), (a.gardien, 0)];
      final rates = <Joueur, int>{};
      final encaisses = <Joueur, int>{};
      while (!x.termine) {
        x.reprendre();
        final indispo = {for (final j in a.feuille) if (x.indisponible(j) != null) j};
        final p = x.suivante()!;
        if (p.type != TypeAttaque.septMetres) continue;
        jets++;
        if (p.but) buts++;
        if (p.att == 0) {
          // Une exclusion purgée pendant l'action peut libérer le joueur : on ne juge que les cas nets.
          if (indispo.isEmpty) {
            final attendu = a.tireurs7.firstWhere((t) => t.$2 == 0 || (rates[t.$1] ?? 0) < t.$2).$1;
            expect(p.tireur, attendu);
            if (attendu != banc.first) suivants++;
          }
          if (!p.terrainA.contains(p.tireur)) duBanc++;
          if (!p.but) rates[p.tireur!] = (rates[p.tireur!] ?? 0) + 1;
        } else {
          final gb = p.gardien7 ?? a.gardien;
          if (indispo.isEmpty) expect(gb, a.gardiens7.firstWhere((t) => t.$2 == 0 || (encaisses[t.$1] ?? 0) < t.$2).$1);
          if (p.gardien7 != null) gardiensEntres++;
          if (p.but) encaisses[gb] = (encaisses[gb] ?? 0) + 1;
        }
      }
    }
    // ignore: avoid_print
    print('$jets jets de 7 m, ${(100 * buts / jets).round()} % réussis, $duBanc tireurs et $gardiensEntres gardiens entrés, $suivants fois le suivant');
    expect(duBanc, greaterThan(0));
    expect(gardiensEntres, greaterThan(0));
    expect(suivants, greaterThan(0));
  });

  test('Placement et chronomètre', () {
    double distance(P p, int d) {
      final u = d == 1 ? 40 - p.x : p.x;
      final v = p.y < 8.5 ? 8.5 - p.y : p.y > 11.5 ? p.y - 11.5 : 0.0;
      return sqrt(u * u + v * v);
    }

    var sept = 0, francs = 0;
    for (var g = 0; g < 12; g++) {
      final x = preparerMatch(m, eq[0], eq[1 + g % 9], Random(g));
      x.a.tireurs7 = [(x.a.feuille.lastWhere((j) => j.poste != Poste.gb && !x.a.terrain.values.contains(j)), 0)];
      final lec = Lecteur(x);
      while (!x.termine) {
        x.reprendre();
        final p = x.suivante()!;
        final d = sensAttaque(p.att, p.miTemps);
        final etapes = lec.scenario(p);
        final places = <Joueur, P>{};
        final dedans = {...lec.surTerrain};
        for (final e in etapes) {
          places.addAll(e.cibles);
          dedans
            ..removeAll(e.sortent)
            ..addAll(e.entrent);
          if (!e.arret || e.cibles.isEmpty) continue;
          final att = dedans.where((j) => x.eq(p.att).feuille.contains(j) && j.poste != Poste.gb);
          if (e.balleA != null) {
            sept++;
            expect(dedans, contains(p.tireur));
            if (!x.blesses.any((j) => j.poste == Poste.gb)) expect(dedans.where((j) => j.poste == Poste.gb).length, 2);
            for (final j in dedans.where((j) => j != p.tireur && j.poste != Poste.gb)) {
              expect(distance(places[j]!, d), greaterThan(9.9)); // le rond entier derrière la ligne
              expect((places[j]! - point(d, 7, 10)).norme, greaterThan(3));
            }
          } else {
            francs++;
            for (final j in att) {
              expect(distance(places[j]!, d), greaterThan(9.5));
            }
          }
        }
      }
    }
    expect(sept, greaterThan(20));
    expect(francs, greaterThan(20));

    // Chronomètre arrêté pendant la préparation du jet, et jamais en arrière.
    final x = preparerMatch(m, eq[0], eq[1], Random(5));
    final lec = Lecteur(x);
    var avant = 0.0;
    while (!lec.fini) {
      if (lec.attente) {
        x.reprendre();
        lec.attente = false;
      }
      lec.avancer(0.05);
      expect(lec.horloge, greaterThanOrEqualTo(avant - 1e-6));
      avant = lec.horloge;
    }
    expect(lec.horloge, closeTo(3600, 1e-6));
  });

  test('Parler à un joueur', () {
    final j = m.effectifDe(m.moi).first..moral = 50;
    j.perso = Personnalite.bosseur;
    j.derniereNote = 8;
    expect(peutParler(m, j), isTrue);
    parlerA(m, j, Discours.feliciter);
    expect(j.moral, 58);
    expect(j.elan, greaterThan(0));
    expect(peutParler(m, j), isFalse);
    expect(reactionDiscours(j, Discours.recadrer, 8).$1, lessThan(0)); // injuste
    expect(reactionDiscours(j, Discours.recadrer, 4).$1, greaterThan(0));
    final copie = Joueur.depuisJson(jsonDecode(jsonEncode(j.versJson())));
    expect((copie.derniereNote, copie.discussion, copie.elan), (j.derniereNote, j.discussion, j.elan));
  });

  test('Étoiles et ancienne sauvegarde', () {
    expect(metalEtoiles(etoilesNiveau(noteDuNiveau(12))), 0);
    expect(metalEtoiles(etoilesNiveau(noteDuNiveau(8))), 0);
    expect(metalEtoiles(etoilesNiveau(noteDuNiveau(4))), 1);
    expect(metalEtoiles(etoilesNiveau(noteDuNiveau(1))), 2);
    expect(texteEtoiles(7.5), '2½★ argent');
    expect(texteEtoiles(0.5), '½★ bronze');
    final c = m.monClub;
    final json = jsonDecode(jsonEncode(c.versJson())) as Map<String, dynamic>;
    json
      ..remove('t7s')
      ..remove('g7s')
      ..remove('s7')
      ..['t7'] = 42;
    final neuf = creerMonde(fixe, m.moi, 7).clubs.firstWhere((x) => x.effectif == null);
    neuf.chargerJson(json);
    expect(neuf.tireurs7, [(42, 0)]);
    expect(neuf.gardiens7, isEmpty);
  });

  test('Flèches de progression', () {
    final c = m.monClub;
    final compte = <int, int>{}, vise = <int, int>{};
    for (final j in c.effectif!) {
      final sans = progresParSemaine(c, j);
      c.travailIndiv[j.id] = Attr.passe;
      final avec = progresParSemaine(c, j);
      c.travailIndiv.remove(j.id);
      expect(avec[Attr.passe]!.$1, closeTo(sans[Attr.passe]!.$1 * 2.5, 1e-9));
      for (final x in sans.values) {
        compte.update(niveauProgres(x.$1 - x.$2), (n) => n + 1, ifAbsent: () => 1);
      }
      vise.update(niveauProgres(avec[Attr.passe]!.$1), (n) => n + 1, ifAbsent: () => 1);
    }
    // ignore: avoid_print
    print('Flèches sans programme : $compte ; qualité travaillée : $vise');
    final j = c.effectif!.first..blessure = null;
    final avant = j.v(Attr.passe);
    j.repere = null;
    c.travailIndiv[j.id] = Attr.passe;
    j.progresFins[Attr.passe.index] = 0.9999;
    entrainer(c, Random(1));
    expect(j.gain(Attr.passe), j.v(Attr.passe) - avant);
    expect(j.gain(Attr.passe), 1);
    expect(Joueur.depuisJson(jsonDecode(jsonEncode(j.versJson()))).gain(Attr.passe), 1);
  });
}
