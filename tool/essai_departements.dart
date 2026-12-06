// Joue trois saisons dans des départements variés, puis relit la sauvegarde.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import '../lib/modele/creation.dart';
import '../lib/modele/sauvegarde.dart';
import '../lib/modele/vie.dart';

void main() async {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final leger = creerMondeLeger(fixe);
  final dossier = Directory.systemTemp.createTempSync('sept');
  for (final nom in ['Roubaix Handball Club', 'Étoile Châteauroux', 'Condom HBC', 'Briançon Hand', 'Avenir Bercy']) {
    final moi = leger.clubs.indexWhere((c) => c.nom == nom);
    final m = creerMonde(fixe, moi, 7);
    final r = Random(3);
    for (var s = 0; s < 3; s++) {
      while (!m.saisonFinie) {
        semaineSuivante(m, r);
      }
      finDeSaison(m, r);
    }
    final f = File('${dossier.path}/essai.sav');
    await enregistrer(m, f);
    final m2 = await charger(fixe, f);
    final tailles = [for (final d in m.divisions) for (final p in d.poules) p.equipes.length]..sort();
    print('$nom : ${m.divisionDe(m.monEquipe).nom} (${m.nomZone(m.divisionDe(m.monEquipe))}), '
        'relue ${m2 != null && m2.saison == m.saison}, poules de ${tailles.first} à ${tailles.last}');
  }
  dossier.deleteSync(recursive: true);
}
