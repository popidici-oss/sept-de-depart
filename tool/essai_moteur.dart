import 'dart:math';
import '../lib/moteur.dart';
import '../lib/animation.dart';

void main() {
  meilleurs();
  var tot = 0, n = 300, poss = 0, excl = 0, sept = 0, ecartMax = 0, nuls = 0;
  final r = Random(1);
  for (var i = 0; i < n; i++) {
    final a = genererEquipe(r, 'A', 0, Systeme.values[i % 3]);
    final b = genererEquipe(r, 'B', 0, Systeme.values[(i ~/ 3) % 3]);
    final m = Match(a, b, r)..simuler();
    tot += m.scoreA + m.scoreB;
    poss += m.possessions.length;
    excl += m.stats.values.fold(0, (s, x) => s + x.exclusions);
    sept += m.stats.values.fold(0, (s, x) => s + x.septM);
    ecartMax = max(ecartMax, (m.scoreA - m.scoreB).abs());
    if (m.scoreA == m.scoreB) nuls++;
    final l = Lecteur(m)..toutJouer();
    if (l.scoreA != m.scoreA || l.scoreB != m.scoreB) throw 'écart lecteur';
  }
  print('buts/équipe ${(tot / n / 2).toStringAsFixed(1)}  actions ${poss / n}  '
      'exclusions ${excl / n}  7m ${sept / n}  écart max $ecartMax  nuls $nuls');
  final r2 = Random(5);
  final m = Match(genererEquipe(r2, 'A', 0, Systeme.d60), genererEquipe(r2, 'B', 0, Systeme.d321), r2)..simuler();
  for (final p in m.possessions.take(12)) print(p.texte);
}
void meilleurs() {
  final r = Random(3); var tot = 0; var mx = 0;
  for (var i = 0; i < 300; i++) {
    final m = Match(genererEquipe(r, 'A', 0, Systeme.d60), genererEquipe(r, 'B', 0, Systeme.d51), r)..simuler();
    final b = m.stats.values.map((s) => s.buts).reduce(max); tot += b; mx = max(mx, b);
  }
  print('meilleur buteur moyen ${tot / 300}  max $mx');
}
