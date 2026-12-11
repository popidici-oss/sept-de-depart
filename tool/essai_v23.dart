// Vérifie les nouveautés de la version 23 sur une vraie partie (rien n'est enregistré) :
// dart run tool/essai_v23.dart partie.sav
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:sept_de_depart/modele/jeunes.dart';
import 'package:sept_de_depart/modele/sauvegarde.dart';
import 'package:sept_de_depart/modele/vie.dart';
import 'package:sept_de_depart/moteur.dart';

void main(List<String> a) async {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final m = (await charger(fixe, File(a[0])))!;
  final c = m.monClub;
  final eff = m.effectifDe(m.moi);
  Joueur nomme(String n) => eff.firstWhere((j) => j.nom == n);
  final adv = m.classement(m.pouleDe(m.monEquipe)).where((x) => x.equipe != m.monEquipe).map((x) => x.equipe).toList();

  // Joue quelques matchs et compte, pour un joueur, ses défenses et ses attaques placées.
  (int, int, Map<PlaceDef, int>) suivre(Joueur j, int n) {
    var def = 0, att = 0;
    final places = <PlaceDef, int>{};
    for (var g = 0; g < n; g++) {
      final x = preparerMatch(m, m.monEquipe, adv[g % adv.length], Random(g));
      while (!x.termine) {
        x.reprendre();
        final p = x.suivante()!;
        if (p.type != TypeAttaque.placee) continue;
        final present = p.terrainA.contains(j) && !p.absents.contains(j);
        if (!present) continue;
        if (p.att == 1) {
          def++;
          final defs = x.a.defenseursDeChamp({...p.absents});
          final pl = x.a.placesDefenseurs(defs)[j];
          if (pl != null) places[pl] = (places[pl] ?? 0) + 1;
        } else {
          att++;
        }
      }
    }
    return (def, att, places);
  }

  final laporte = eff.firstWhere((j) => j.poste == Poste.def);
  print('1. Staff aux commandes : ${laporte.complet} sur la feuille ? ${feuilleDe(m, m.moi).contains(laporte)}');
  print('   ${suivre(laporte, 4)} (défenses, attaques placées, places)');

  // 2. Réglage manuel : Laporte entre à la place du pivot, et défend en central gauche ; le pivot passe demi gauche.
  final camp = campDe(m, m.moi);
  c.rotationsAuto = false;
  c.rotations
    ..clear()
    ..[Poste.piv] = laporte.id;
  c.placesDef
    ..clear()
    ..[Poste.piv] = PlaceDef.centreG
    ..[Poste.dc] = PlaceDef.centreD;
  print('2. Laporte remplace ${camp.terrain[Poste.piv]!.court} en défense, en central gauche : ${suivre(laporte, 4)}');
  final piv = camp.terrain[Poste.piv]!;
  print('   Le pivot ${piv.court} : ${suivre(piv, 2)}');
  print('   Le DC ${camp.terrain[Poste.dc]!.court} : ${suivre(camp.terrain[Poste.dc]!, 2)}');

  // 3. Base arrière : Cissé titulaire au demi-centre.
  final cisse = nomme('Cissé');
  c.titulaires = [cisse.id];
  c.postesTitulaires[cisse.id] = Poste.dc;
  final c2 = campDe(m, m.moi);
  print('3. Cissé au DC : ${c2.terrain[Poste.dc]?.court}, habitude ${cisse.familiarite(Poste.dc)} %, '
      'note ${cisse.noteA(Poste.dc).toStringAsFixed(1)} au DC contre ${cisse.note.toStringAsFixed(1)} à son poste ; ArG : ${c2.terrain[Poste.arg]?.court}');
  c.titulaires = [];
  c.postesTitulaires.clear();

  // 4. Combinaisons : ce que disent les commentaires.
  c.tactique.combinaisons = {Combinaison.libre: 1, Combinaison.decalage: 3, Combinaison.croiseOppose: 3, Combinaison.croisePivot: 3};
  var reussies = 0, fausses = 0, lues = 0;
  final exemples = <String>[];
  for (var g = 0; g < 4; g++) {
    final x = preparerMatch(m, m.monEquipe, adv[g % adv.length], Random(50 + g));
    while (!x.termine) {
      x.reprendre();
      final p = x.suivante()!;
      if (p.att != 0 || p.combinaison == Combinaison.libre || p.type != TypeAttaque.placee || p.tireur == null) continue;
      final poste = x.a.terrain.entries.where((e) => e.value == p.tireur).firstOrNull?.key;
      final ok = p.texte.contains('bien joué');
      if (ok) {
        reussies++;
        final attendu = switch (p.combinaison) {
          Combinaison.decalage => p.zone == 'aile',
          Combinaison.croisePivot => poste == Poste.piv,
          Combinaison.croiseOppose => p.zone == 'loin',
          _ => true,
        };
        if (!attendu) fausses++;
      }
      if (p.texte.contains('a lu')) lues++;
      if (exemples.length < 10 && (ok || p.texte.contains('a lu'))) exemples.add('${infoCombinaison[p.combinaison]!.$1} -> ${p.texte}');
    }
  }
  print('4. Combinaisons réussies : $reussies (dont $fausses qui ne finissent pas par leur tir), lues par la défense : $lues');
  exemples.forEach(print);

  // 5. Réserve et -18 ans.
  final perez = nomme('Perez');
  final dubois = nomme('Dubois');
  dubois.reserve = true;
  print('5. Dubois en réserve : sur la feuille ? ${feuilleDe(m, m.moi).contains(dubois)}');
  print('   Renvoyer Perez (${perez.age} ans) : ${renvoyerEnJeunes(m, perez) ?? 'fait'} ; dans les -18 : ${m.jeunes18.contains(perez)} ; '
      'Cissé (${cisse.age} ans) : ${renvoyerEnJeunes(m, cisse)}');
}
