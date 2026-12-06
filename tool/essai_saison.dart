import 'dart:math';
import '../lib/moteur.dart';
import '../lib/saison.dart';

void main() {
  final r = Random(11);
  final s = Saison.nouvelle(Saison.creerClubs(r), 0, r);
  final premiers = <String, int>{};
  for (var annee = 0; annee < 5; annee++) {
    while (!s.finie) {
      final m = s.preparerMonMatch(r)..simuler();
      s.terminerJournee(m, r);
    }
    final c = s.classement();
    premiers[s.equipes[c.first.equipe].nom] = (premiers[s.equipes[c.first.equipe].nom] ?? 0) + 1;
    if (annee == 0) {
      for (final l in c) {
        print('${s.equipes[l.equipe].nom.padRight(26)} niv ${s.equipes[l.equipe].niveau}  ${l.pts} pts  ${l.g}-${l.n}-${l.p}  ${l.bp}:${l.bc}');
      }
      final b = s.buteurs().take(3).map((x) => '${x.$1.court} ${x.$1.butsSaison}').join(', ');
      print('buteurs : $b');
      final e = s.equipes[5];
      print('matchs joués : ${e.effectif.map((j) => '${abrPoste[j.poste]}:${j.matchsSaison}').join(' ')}');
      final s2 = Saison.charger()!;
      if (s2.classement().first.pts != c.first.pts || s2.equipes[3].effectif[5].nom != s.equipes[3].effectif[5].nom) throw 'sauvegarde';
      print('sauvegarde relue OK');
    }
    s.nouvelleSaison(r);
  }
  print('champions sur 5 saisons : $premiers');
}
