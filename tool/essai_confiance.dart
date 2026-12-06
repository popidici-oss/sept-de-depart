import 'dart:convert';
import 'dart:io';
import 'dart:math';
import '../lib/modele/creation.dart';
import '../lib/modele/vie.dart';

void main() {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final m0 = creerMonde(fixe, 0, 42);
  final bas = m0.divisions.where((d) => d.niveau >= 12).first.poules.first.equipes.first;
  final m = creerMonde(fixe, m0.equipes[bas].club, 42);
  final r = Random(1);
  for (var s = 0; s < 2; s++) {
    while (!m.saisonFinie) {
      final c0 = m.confiance;
      final moi = m.monEquipe;
      final p = m.pouleDe(moi);
      final rc = m.semaine < p.journees.length ? p.journees[m.semaine].where((x) => x.concerne(moi)).firstOrNull : null;
      final adv = rc == null ? null : (rc.dom == moi ? rc.ext : rc.dom);
      final fm = m.forceReelle(moi), fa = adv == null ? 0 : m.forceReelle(adv);
      semaineSuivante(m, r);
      if (rc != null) stdout.write('${fm.toStringAsFixed(1)}/${fa.toStringAsFixed(1)} ${rc.dom == moi ? rc.bd : rc.be}-${rc.dom == moi ? rc.be : rc.bd} ${m.confiance - c0} | ');
    }
    print('\nfin saison confiance ${m.confiance}');
    finDeSaison(m, r);
    print('après fin de saison ${m.confiance}');
  }
}
