// Le niveau des pros reste-t-il stable au fil des saisons ? dart run tool/essai_pros.dart partie.sav
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:sept_de_depart/modele/joueur.dart';
import 'package:sept_de_depart/modele/sauvegarde.dart';
import 'package:sept_de_depart/modele/vie.dart';

void main(List<String> a) async {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  var m = (await charger(fixe, File(a[0])))!;
  final r = Random(5);
  for (var s = 0; s <= 6; s++) {
    for (final niv in [1, 2]) {
      final cl = [for (final c in m.clubs) if (c.pays == 'FRA' && m.niveauClub(c.idx) == niv) m.effectifDe(c.idx)];
      final n = [for (final e in cl) for (final j in e) j.note]..sort();
      print('${m.saison} niveau $niv : ${n.length} joueurs, médiane ${n[n.length ~/ 2].toStringAsFixed(1)}, 5 étoiles or ${n.where((x) => etoilesNiveau(x) >= 15).length}');
    }
    if (s == 6) break;
    while (!m.saisonFinie) {
      semaineSuivante(m, r);
    }
    finDeSaison(m, r);
    final ids = [for (final c in m.clubs) ...?c.effectif, ...m.libres, ...m.jeunes18, ...m.jeunesProposes].map((j) => j.id).toList();
    if (ids.toSet().length != ids.length) print('DOUBLONS : ${ids.length - ids.toSet().length}');
    m = depuisJson(fixe, jsonDecode(jsonEncode(versJsonComplet(m))));
  }
}
