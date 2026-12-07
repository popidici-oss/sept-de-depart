// Rotations attaque / défense choisies à l'avance ; noms touchables dans les textes.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:sept_de_depart/animation.dart';
import 'package:sept_de_depart/ecrans/liens.dart';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/vie.dart';
import 'package:sept_de_depart/moteur.dart';

void main() {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final l = creerMondeLeger(fixe);
  final eq = l.divisions.firstWhere((d) => d.niveau == 8).poules.first.equipes;
  final m = creerMonde(fixe, l.equipes[eq.first].club, 7);
  final c = m.monClub;

  test('Rotations', () {
    final camp0 = campDe(m, m.moi);
    final banc = m.effectifDe(m.moi).where((j) => j.poste != Poste.gb && !camp0.terrain.values.contains(j)).toList();
    c.rotationsAuto = false;
    c.rotations
      ..clear()
      ..addAll({Poste.arg: banc[0].id, Poste.dc: banc[1].id});
    var defenses = 0, attaques = 0, contres = 0, exclus = 0;
    for (var g = 0; g < 150; g++) {
      final x = preparerMatch(m, m.monEquipe, eq.firstWhere((e) => e != m.monEquipe), Random(g));
      expect(x.a.enDefense, {Poste.arg: banc[0], Poste.dc: banc[1]});
      final lec = Lecteur(x);
      while (!x.termine) {
        x.reprendre();
        final deja = x.a.terrain.values.toSet();
        final p = x.suivante()!;
        lec.scenario(p);
        final dehors = p.absents.where(x.a.feuille.contains).length;
        final la = p.terrainA.where((j) => !p.absents.contains(j)).toList();
        expect(la.length, 7 - dehors);
        expect(p.terrainA.toSet().length, p.terrainA.length);
        if (p.exclu != null && banc.take(2).contains(p.exclu)) exclus++;
        // On ne juge que les actions sans blessé, exclu, ni défenseur devenu titulaire.
        if (dehors > 0 || p.exclu != null || x.blesses.isNotEmpty || x.disqualifies.isNotEmpty || deja.any(banc.take(2).contains)) continue;
        final contre = p.type == TypeAttaque.contreAttaque;
        final defend = (p.att == 1) != contre; // sur contre-attaque, personne ne change
        expect(la.contains(banc[0]), defend, reason: '$contre ${p.att}');
        expect(la.contains(banc[1]), defend);
        defend ? defenses++ : attaques++;
        if (contre) contres++;
      }
    }
    // ignore: avoid_print
    print('$defenses défenses, $attaques attaques, dont $contres contre-attaques ; $exclus exclusions de défenseurs');
    expect(defenses, greaterThan(1000));
    expect(contres, greaterThan(50));
    expect(exclus, greaterThan(0));
    final json = jsonDecode(jsonEncode(c.versJson())) as Map<String, dynamic>;
    expect(json['ro'], {'${Poste.arg.index}': banc[0].id, '${Poste.dc.index}': banc[1].id});
    c.rotationsAuto = true;
  });

  test('Noms dans les textes', () {
    final j = m.effectifDe(m.moi).first;
    final adv = m.clubs[m.equipes[eq.firstWhere((e) => e != m.monEquipe)].club];
    List<Object?> cibles(String t, {List<Joueur> joueurs = const []}) =>
        [for (final x in decouperNoms(m, t, joueurs: joueurs)) if (x.$2 != null) x.$2];
    final t = '${adv.nom} veut ${j.complet}. L\'offre expire bientôt, d\'${j.complet} à ${adv.nom} 2 !';
    expect(decouperNoms(m, t).map((x) => x.$1).join(), t);
    expect(cibles(t), [adv, j, j, adv]);
    expect(cibles('But de ${j.court} (DC)'), isEmpty);
    expect(cibles('But de ${j.court} (DC)', joueurs: [j]), [j]);
    expect(cibles('Rien à signaler.'), isEmpty);
    expect(cibles('${j.complet}eau'), isEmpty); // autre nom qui commence pareil
  });
}
