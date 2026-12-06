import 'dart:math';
import '../lib/saison.dart';
void main(List<String> a) {
  final r = Random(4);
  final s = Saison.nouvelle(Saison.creerClubs(r), 0, r);
  for (var i = 0; i < int.parse(a[0]); i++) { s.terminerJournee(s.preparerMonMatch(r)..simuler(), r); }
  s.enregistrer();
}
