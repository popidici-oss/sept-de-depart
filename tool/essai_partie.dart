// Ouvre une vraie partie (sans la modifier), montre l'effectif et joue quelques matchs d'essai :
// dart run tool/essai_partie.dart partie.sav
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:sept_de_depart/modele/joueur.dart';
import 'package:sept_de_depart/modele/sauvegarde.dart';
import 'package:sept_de_depart/modele/vie.dart';
import 'package:sept_de_depart/moteur.dart';

void main(List<String> a) async {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final m = (await charger(fixe, File(a[0])))!;
  final c = m.monClub;
  print('${c.nom}, niveau ${m.niveauClub(m.moi)}, saison ${m.saison}, semaine ${m.semaine}');
  print('Message : ${m.messages.first.titre}');
  final eff = m.effectifDe(m.moi);
  for (final j in [...eff]..sort((x, y) => x.poste.index.compareTo(y.poste.index))) {
    print('${abrPoste[j.poste]} ${j.complet}, ${j.age} ans : note ${j.note.toStringAsFixed(1)} (${texteEtoiles(etoilesNiveau(j.note))}), '
        'défense ${j.defense.toStringAsFixed(1)}${j.reserve ? ' [réserve]' : ''}${j.disponible ? '' : ' [blessé]'}'
        '${[for (final p in baseArriere) if (j.polyvalenceArriere(p) != null) '${abrPoste[p]} ${j.familiarite(p)} %'].join(', ').let((s) => s.isEmpty ? '' : ' ; $s')}');
  }
  print('-18 ans : ${m.jeunes18.length} ; rotations auto : ${c.rotationsAuto} ${c.rotations}');
  final camp = campDe(m, m.moi);
  print('Sept : ${camp.terrain.entries.map((e) => '${abrPoste[e.key]} ${e.value.court}').join(', ')}');
  print('En défense : ${camp.enDefense.entries.map((e) => '${e.value.court} pour ${camp.terrain[e.key]?.court}').join(', ')}');
  final adv = m.pouleDe(m.monEquipe);
  final l = m.classement(adv).where((x) => x.equipe != m.monEquipe).map((x) => x.equipe).toList();
  var bp = 0, bc = 0;
  for (var g = 0; g < 6; g++) {
    final x = preparerMatch(m, m.monEquipe, l[g % l.length], Random(g));
    x.simuler();
    bp += x.scoreA;
    bc += x.scoreB;
    print('${m.nomEquipe(l[g % l.length])} : ${x.scoreA}-${x.scoreB}');
  }
  print('Moyenne : ${(bp / 6).toStringAsFixed(1)} - ${(bc / 6).toStringAsFixed(1)}');
  // Relecture de la sauvegarde (en mémoire seulement).
  final tmp = File('${Directory.systemTemp.path}/essai-partie.sav');
  await enregistrer(m, tmp);
  final m2 = (await charger(fixe, tmp))!;
  print('Relue : ${m2.monClub.nom}, ${m2.effectifDe(m2.moi).length} joueurs');
  await tmp.delete();
}

extension on String {
  String let(String Function(String) f) => f(this);
}
