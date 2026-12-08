// Progrès de mon équipe, saison après saison, à partir d'une vraie partie : dart run tool/essai_progres.dart partie.sav
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:sept_de_depart/modele/sauvegarde.dart';
import 'package:sept_de_depart/modele/vie.dart';

void main(List<String> a) async {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final m = (await charger(fixe, File(a[0])))!;
  final r = Random(5);
  final suivis = [...m.effectifDe(m.moi)];
  void bilan() => print('${m.saison} niveau ${m.niveauClub(m.moi)} solde ${m.monClub.solde.round()} : '
      '${suivis.where((j) => m.effectifDe(m.moi).contains(j)).map((j) => '${j.nom} ${j.age}a ${j.note.toStringAsFixed(1)}/${j.potentiel}').join(', ')}');
  bilan();
  for (var s = 0; s < 3; s++) {
    while (m.prepa > 0) {
      semainePreparation(m, r);
    }
    while (!m.saisonFinie) {
      semaineSuivante(m, r);
    }
    finDeSaison(m, r);
    bilan();
  }
}
