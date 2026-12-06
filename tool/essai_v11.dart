import 'dart:convert';
import 'dart:io';
import 'dart:math';
import '../lib/modele/monde.dart';
import '../lib/modele/creation.dart';
import '../lib/modele/vie.dart';
import '../lib/modele/sauvegarde.dart';
import '../lib/modele/europe.dart';

void main() async {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final m0 = creerMonde(fixe, 0, 7);
  // Un club pro français (niveau 1) et un club amateur (niveau 8).
  final pro = m0.equipes[m0.divisions.firstWhere((d) => d.niveau == 1 && d.pays == 'FRA').poules.first.equipes.first].club;
  final ama = m0.equipes[m0.divisions.firstWhere((d) => d.niveau == 8).poules.first.equipes.first].club;
  for (final moi in [pro, ama]) {
    final m = creerMonde(fixe, moi, 7);
    final r = Random(3);
    print('== ${m.monClub.nom} niveau ${m.niveauClub(moi)}');
    for (var s = 0; s < 3; s++) {
      while (!m.saisonFinie) { semaineSuivante(m, r); }
      for (final c in m.europe) {
        print('  ${c.nom}: étape ${c.etape}/${c.dates.length} dates ${c.dates} restants ${c.restants.length} vainqueur ${c.restants.length == 1 ? m.nomEquipe(c.restants.first) : '-'}');
      }
      final msg = m.messages.map((x) => x.titre).toList();
      print('  mutations ${msg.where((t) => t.startsWith('Mutation')).length}, blessures ${msg.where((t) => t.startsWith('Blessure')).length}, rechutes ${m.messages.where((x) => x.texte.contains('fragilité')).length}');
      print('  europe: ${msg.where((t) => t.contains('Europe')).take(14).toList()}');
      finDeSaison(m, r);
    }
    final f = File('/tmp/claude-1000/s/702662232203/scratchpad/v11.sav');
    await enregistrer(m, f);
    final m2 = await charger(fixe, f);
    print('  relu: ${m2!.europe.map((c) => '${c.groupes.length} poules, étape ${c.etape}').toList()}');
    final fr = m.monClub.effectif!.where((j) => j.zoneFragile != null).length;
    print('  joueurs avec zone fragile : $fr');
  }
}
