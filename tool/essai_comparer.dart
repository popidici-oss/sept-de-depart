// Compare un joueur de ma partie aux joueurs de Division 1 : dart run tool/essai_comparer.dart partie.sav Nom
import 'dart:convert';
import 'dart:io';
import 'package:sept_de_depart/modele/joueur.dart';
import 'package:sept_de_depart/modele/sauvegarde.dart';
import 'package:sept_de_depart/modele/transferts.dart';

void main(List<String> a) async {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final m = (await charger(fixe, File(a[0])))!;
  final x = m.effectifDe(m.moi).firstWhere((j) => j.nom == a[1]);
  print('${x.complet}, ${x.age} ans, ${nomPoste[x.poste]} : note ${x.note.toStringAsFixed(2)}, potentiel ${x.potentiel}, ${texteEtoiles(etoilesNiveau(x.note))}');
  print(Attr.values.where((t) => !attrsGardien.contains(t)).map((t) => '${nomAttr[t]} ${x.v(t)}').join(', '));
  for (final niv in [1, 2, 3, 4]) {
    final l = [
      for (final c in m.clubs)
        if (c.pays == 'FRA' && m.niveauClub(c.idx) == niv) for (final j in effectifVisible(m, c)) (j, c)
    ];
    final p = l.where((e) => e.$1.poste == x.poste).toList()..sort((u, v) => v.$1.note.compareTo(u.$1.note));
    final n = l.map((e) => e.$1.note).toList()..sort();
    print('Niveau $niv : ${l.length} joueurs, notes ${n.first.toStringAsFixed(1)} / médiane ${n[n.length ~/ 2].toStringAsFixed(1)} / ${n.last.toStringAsFixed(1)} ; '
        'plus faibles que lui : ${n.where((y) => y < x.note).length} ; à son poste ${p.where((e) => e.$1.note < x.note).length} sur ${p.length}, '
        'le meilleur ${p.first.$1.note.toStringAsFixed(1)}, le moins bon ${p.last.$1.note.toStringAsFixed(1)}');
  }
}
