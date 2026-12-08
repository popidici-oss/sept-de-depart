// Efficacité de chaque combinaison (buts par attaque placée), jouée une fois sur deux, pour régler « equilibre ».
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/vie.dart';
import 'package:sept_de_depart/moteur.dart';

void main(List<String> args) {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final l = creerMondeLeger(fixe);
  final n = args.isEmpty ? 400 : int.parse(args[0]);
  final eq = l.divisions.firstWhere((d) => d.niveau == 8).poules.first.equipes;
  final m = creerMonde(fixe, l.equipes[eq.first].club, 7);
  for (final c in [null, ...Combinaison.values]) {
    var essais = 0, buts = 0, total = 0, placees = 0, butsP = 0;
    for (var g = 0; g < n; g++) {
      final x = preparerMatch(m, eq[g % 6], eq[6 + g % 5], Random(g));
      for (final k in [x.a, x.b]) {
        k.tactique.defense = Systeme.values[g % 3 == 2 ? 1 + g % 2 : 0];
        if (c != null) k.tactique.combinaisons = {Combinaison.libre: 3, c: c == Combinaison.libre ? 0 : 1};
      }
      x.simuler();
      total += x.scoreA + x.scoreB;
      for (final p in x.possessions.where((p) => p.type != TypeAttaque.contreAttaque)) {
        if (c == null || p.combinaison == c) {
          essais++;
          if (p.but) buts++;
        }
        placees++;
        if (p.but) butsP++;
      }
    }
    print('${c?.name ?? 'staff'} : ${(buts / max(1, essais) * 100).toStringAsFixed(1)} % sur $essais ; '
        'toutes attaques ${(butsP / placees * 100).toStringAsFixed(1)} % ; ${(total / n).toStringAsFixed(1)} buts par match');
  }
}
