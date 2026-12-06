import 'dart:convert';
import 'dart:io';
import 'dart:math';
import '../lib/modele/monde.dart';
import '../lib/modele/creation.dart';
import '../lib/modele/vie.dart';
import '../lib/modele/sauvegarde.dart';
import '../lib/modele/transferts.dart';

void main() async {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final sw = Stopwatch()..start();
  // Un club du plus bas niveau (Promotion de Gironde).
  final m0 = creerMonde(fixe, 0, 42);
  final bas = m0.divisions.where((d) => d.niveau >= 12).first.poules.first.equipes.first;
  final moi = m0.equipes[bas].club;
  final m = creerMonde(fixe, moi, 42);
  print('création ${sw.elapsedMilliseconds} ms ; mon club ${m.monClub.nom} niveau ${m.niveauClub(moi)} ; ${m.divisionDe(m.monEquipe).nom}');
  final r = Random(2);
  for (var s = 0; s < 3; s++) {
    sw.reset();
    while (!m.saisonFinie) { semaineSuivante(m, r); }
    final t1 = sw.elapsedMilliseconds;
    final p = m.pouleDe(m.monEquipe);
    final cl = m.classement(p);
    final b = finDeSaison(m, r);
    print('saison ${m.saison - 1}: ${t1} ms semaines, fin ${sw.elapsedMilliseconds - t1} ms ; rang ${cl.indexWhere((l) => l.equipe == m.monEquipe) + 1}/${cl.length} ; niveau maintenant ${m.niveauClub(moi)} ; solde ${m.monClub.solde.round()} ; confiance ${m.confiance}');
    for (final l in b.lignes.take(6)) print('   $l');
  }
  // tailles des divisions
  final tailles = <int, int>{};
  for (final d in m.divisions) { tailles[d.niveau] = (tailles[d.niveau] ?? 0) + d.poules.fold(0, (s, p) => s + p.equipes.length); }
  print('équipes par niveau : $tailles');
  print(m.historique.where((h) => h.contains('Coupe') || h.contains('Élite')).toList());
  print(m.messages.where((x) => x.titre.contains('Coupe') || x.titre.contains('Offre')).map((x) => x.titre).take(12).toList());
  final eff = m.effectifDe(moi);
  print('mon effectif ${eff.length} : ${eff.map((j) => '${j.court} ${j.age}a ${j.note.toStringAsFixed(1)}').take(6).join(', ')}');
  sw.reset();
  final f = File('/tmp/claude-1000/s/702662232203/scratchpad/essai.sav');
  await enregistrer(m, f);
  final m2 = await charger(fixe, f);
  print('sauvegarde ${f.lengthSync() ~/ 1024} Ko en ${sw.elapsedMilliseconds} ms ; relue : ${m2!.monClub.nom} saison ${m2.saison} ; effectifs ${m2.clubs.where((c) => c.effectif != null).length}');
  sw.reset();
  final res = rechercher(m, ligue: m.monClub.ligue, noteMin: 9);
  print('recherche dans la ligue : ${res.length} joueurs en ${sw.elapsedMilliseconds} ms');
  final j = res.firstWhere((x) => x.$2 != null && distanceKm(x.$2!.lat, x.$2!.lon, m.monClub.lat, m.monClub.lon) > 80).$1;
  print('offre sans emploi à un joueur lointain : ${evaluer(m, j, Proposition(salaireDemande(m, j), 2, false, 1000)).raison}');
}
