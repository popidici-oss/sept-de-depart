// Mesure l'effet des choix de l'entraîneur sur les résultats, sur une vraie partie (rien n'est enregistré).
// La partie est relue avant chaque réglage : les matchs d'essai (blessures, moral) ne faussent pas la suite.
// dart run tool/essai_influence.dart partie.sav [matchs]
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:sept_de_depart/modele/club.dart' show Seance;
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/monde.dart';
import 'package:sept_de_depart/modele/sauvegarde.dart';
import 'package:sept_de_depart/modele/vie.dart';
import 'package:sept_de_depart/moteur.dart';

late Map<String, dynamic> fixe;
late int n;

late String source;

// Une vraie partie (fichier .sav), ou une partie générée : « niveau:6 » (un club d'une division de ce niveau).
Future<Monde> ouvrir() async {
  if (!source.startsWith('niveau:')) return (await charger(fixe, File(source)))!;
  final niv = int.parse(source.substring(7));
  final l = creerMondeLeger(fixe);
  final eq = l.divisions.firstWhere((d) => d.niveau == niv).poules.first.equipes;
  return creerMonde(fixe, l.equipes[eq.first].club, 7);
}

Future<void> mesure(String nom, void Function(Monde m, Club c, List<Joueur> eff) regler) async {
  final m = await ouvrir();
  final c = m.monClub;
  final eff = m.effectifDe(m.moi);
  regler(m, c, eff);
  final adv = m.classement(m.pouleDe(m.monEquipe)).where((x) => x.equipe != m.monEquipe).map((x) => x.equipe).toList();
  var ecart = 0, vic = 0, bp = 0;
  for (var g = 0; g < n; g++) {
    final x = preparerMatch(m, m.monEquipe, adv[g % adv.length], Random(1000 + g));
    x.simuler();
    ecart += x.scoreA - x.scoreB;
    bp += x.scoreA;
    if (x.scoreA > x.scoreB) vic++;
  }
  print('${nom.padRight(50)} écart ${(ecart / n).toStringAsFixed(1).padLeft(5)}, ${(bp / n).toStringAsFixed(1)} buts pour, ${((bp - ecart) / n).toStringAsFixed(1)} contre, ${(vic * 100 / n).round()} % de victoires');
}

void main(List<String> a) async {
  fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  source = a[0];
  n = a.length > 1 ? int.parse(a[1]) : 30;
  await mesure('Référence (staff, forme actuelle)', (m, c, e) {});
  await mesure('Forme : tous à 100 %', (m, c, e) => e.forEach((j) => j.forme = 100));
  await mesure('Forme : tous à 40 %', (m, c, e) => e.forEach((j) => j.forme = 40));
  await mesure('Notes : les moins bons titulaires partout', (m, c, e) {
    c.titulaires = [
      for (final p in ordrePostes)
        if (e.any((j) => j.poste == p && j.disponible)) (e.where((j) => j.poste == p && j.disponible).toList()..sort((u, v) => u.note.compareTo(v.note))).first.id
    ];
  });
  await mesure('Sans le meilleur joueur', (m, c, e) => e.reduce((u, v) => u.note >= v.note ? u : v).reserve = true);
  for (final s in Systeme.values) {
    await mesure('Défense ${nomSysteme[s]}', (m, c, e) => c.tactique.defense = s);
  }
  for (final s in Style.values) {
    await mesure('Attaque ${nomStyle[s]}', (m, c, e) => c.tactique.style = s);
  }
  for (final r in Rythme.values) {
    await mesure('Rythme ${nomRythme[r]}', (m, c, e) => c.tactique.rythme = r);
  }
  await mesure('7 contre 6 tout le temps', (m, c, e) => c.tactique.septSix = SeptSix.toujours);
  await mesure('Aucun défenseur spécialiste', (m, c, e) => c.rotationsAuto = false);
  await mesure('Le spécialiste défend à la place du pivot', (m, c, e) {
    final d = e.where((j) => j.poste == Poste.def).firstOrNull;
    c.rotationsAuto = false;
    if (d != null) c.rotations[Poste.piv] = d.id;
  });
  await mesure('Défense mal placée (ailiers au centre)', (m, c, e) {
    c.rotationsAuto = false;
    c.placesDef
      ..[Poste.aig] = PlaceDef.centreG
      ..[Poste.aid] = PlaceDef.centreD
      ..[Poste.dc] = PlaceDef.extG
      ..[Poste.piv] = PlaceDef.extD;
  });
  for (final (nom, x) in [('mise en place défensive', Seance.automatismesDef), ('combinaisons', Seance.automatismesAtt), ('supériorité/infériorité', Seance.tactique)]) {
    await mesure('2 séances : $nom', (m, c, e) => c.seances = [x, x, Seance.physique]);
  }
  await mesure('Aucune séance de préparation', (m, c, e) => c.seances = [Seance.physique, Seance.tir, Seance.physique]);
}
