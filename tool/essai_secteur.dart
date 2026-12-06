import 'dart:convert';
import 'dart:io';
import 'dart:math';
import '../lib/modele/creation.dart';
import '../lib/modele/vie.dart';
import '../lib/modele/joueur.dart';

void main() {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final m0 = creerMondeLeger(fixe);
  final loire = m0.nomsComites.indexWhere((c) => c.toLowerCase().contains('loire') && !c.toLowerCase().contains('atl') && !c.toLowerCase().contains('haute') && !c.toLowerCase().contains('cher') && !c.toLowerCase().contains('indre') && !c.toLowerCase().contains('maine') && !c.toLowerCase().contains('saone'));
  print('comité : ${loire >= 0 ? m0.nomsComites[loire] : 'absent'}');
  var moi = m0.clubs.firstWhere((c) => c.comite == loire, orElse: () => m0.clubs.firstWhere((c) => m0.nomsLigues[c.ligue].contains('Auvergne'))).idx;
  final sw = Stopwatch()..start();
  final m = creerMonde(fixe, moi, 3);
  print('${m.monClub.nom} — ${m.divisionDe(m.monEquipe).nom} (niveau ${m.niveauClub(moi)}) — création ${sw.elapsedMilliseconds} ms');
  print('poules suivies : ${m.actives.length} sur ${m.divisions.fold(0, (s, d) => s + d.poules.length)}');
  for (final (d, p) in m.actives.toList()..sort((a, b) => m.divisions[a.$1].niveau.compareTo(m.divisions[b.$1].niveau))) {
    print('  ${m.divisions[d].niveau} ${m.divisions[d].nom} ${m.nomZone(m.divisions[d])} ${m.divisions[d].poules[p].nom}');
  }
  final r = Random(1);
  sw.reset();
  while (!m.saisonFinie) { semaineSuivante(m, r); }
  print('saison jouée en ${sw.elapsedMilliseconds} ms ; ${m.nbJournees} journées');
  finDeSaison(m, r);
  print('après fin de saison : niveau ${m.niveauClub(moi)}, préparation ${m.prepa} semaines');
  // nationalités et gabarits d'un club pro
  final pro = m.equipes.indexWhere((e) => m.niveauDe(m.equipes.indexOf(e)) == 1);
  final eff = m.effectifDe(m.equipes[pro].club);
  print('${m.clubs[m.equipes[pro].club].nom} : ${eff.map((j) => '${j.court} ${j.nation} ${abrPoste[j.poste]} ${j.taille}cm ${j.poids}kg').take(8).join(' | ')}');
  print('annonces : ${m.annonces.length} ; maîtrise défense : ${m.monClub.autoDef} ; jeunes proposés : ${m.jeunesProposes.length}');
  print('étrangers : ${eff.where((j) => j.nation != 'FRA').length}/${eff.length}');
}
