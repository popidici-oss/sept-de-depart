// Les joueurs à qui le club a trouvé un travail restent, et ceux perdus avant la v19 reviennent.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:sept_de_depart/modele/club.dart';
import 'package:sept_de_depart/modele/creation.dart';
import 'package:sept_de_depart/modele/joueur.dart';
import 'package:sept_de_depart/modele/monde.dart';
import 'package:sept_de_depart/modele/retours.dart';
import 'package:sept_de_depart/modele/sauvegarde.dart';
import 'package:sept_de_depart/modele/transferts.dart';
import 'package:sept_de_depart/modele/vie.dart';

void main() {
  final fixe = jsonDecode(File('assets/monde.json').readAsStringSync());
  final l = creerMondeLeger(fixe);
  final moi = l.equipes[l.divisions.firstWhere((d) => d.niveau == 8).poules.first.equipes.first].club;

  // Recrute avec un travail, puis perd le joueur comme l'ancienne version.
  (Monde, Joueur) perdu(String cas) {
    final m = creerMonde(fixe, moi, 7);
    final j = m.libres.firstWhere((x) => x.age < 28 && x.age > 20);
    signer(m, j, Proposition(0, 2, nomMairie, 0));
    if (cas == 'ancien texte') {
      final i = m.messages.indexWhere((x) => x.titre.startsWith('Arrivée'));
      m.messages[i] = Message(m.saison, 3, m.messages[i].titre,
          '${j.complet} (${nomPoste[j.poste]}, ${j.age} ans) rejoint le club ; un de vos partenaires lui offre un emploi.');
    }
    m.monClub.effectif!.remove(j);
    m.saison++;
    j.age += 2; // l'ancienne version vieillissait deux fois les partants
    if (cas == 'mutation') {
      m.message('Mutation professionnelle : ${j.complet}', 'Muté.');
    } else if (cas != 'messages effacés') {
      m.message('Nouvelle saison', 'Bilan\n${j.complet} déménage pour raisons personnelles et quitte le club.');
    }
    if (cas == 'messages effacés') m.messages.clear();
    if (cas == 'libre' || cas == 'ancien texte' || cas == 'messages effacés') m.libres.add(j);
    if (cas == 'autre club') m.clubs.firstWhere((c) => c.idx != moi && c.effectif != null).effectif!.add(j);
    return (m, j);
  }

  for (final cas in ['libre', 'ancien texte', 'autre club', 'messages effacés', 'mutation', 'disparu']) {
    test('Retour : $cas', () {
      final (m, j) = perdu(cas);
      final s = jsonDecode(jsonEncode(versJsonComplet(m))) as Map<String, dynamic>..remove('ret');
      retrouverJoueurs(depuisJson(fixe, {...s, 'ret': true})); // ne doit lever aucune erreur
      final m2 = depuisJson(fixe, s);
      final x = m2.monClub.effectif!.singleWhere((x) => x.complet == j.complet);
      expect(x.poste, j.poste);
      expect(x.emploi, isTrue);
      if (cas != 'messages effacés') expect(x.age, j.age - 1);
      if (cas != 'mutation' && cas != 'disparu') expect(x.a, j.a);
      expect(m2.libres.any((y) => y.complet == j.complet && y.id == x.id), isFalse);
      expect(m2.clubs.where((c) => c.effectif?.any((y) => y.id == x.id) ?? false).length, 1);
      expect(m2.messages.first.titre, 'Retour de ${j.complet}');
      // Une seule fois : la partie réenregistrée ne relance pas la réparation.
      final m3 = depuisJson(fixe, jsonDecode(jsonEncode(versJsonComplet(m2))));
      expect(m3.monClub.effectif!.length, m2.monClub.effectif!.length);
    });
  }

  test('Un départ voulu reste un départ', () {
    final (m, j) = perdu('x');
    m.monClub.effectif!.add(j);
    m.messages.removeAt(0);
    liberer(m, j);
    final m2 = depuisJson(fixe, jsonDecode(jsonEncode(versJsonComplet(m)))..remove('ret'));
    expect(m2.monClub.effectif!.any((x) => x.complet == j.complet), isFalse);
  });

  test('Avec un travail, il reste de saison en saison', () {
    final m = creerMonde(fixe, moi, 7), r = Random(4);
    final eff = m.effectifDe(moi);
    for (final j in eff) {
      j
        ..age = 22
        ..salaire = 0
        ..emploi = true;
    }
    final tous = [...eff];
    for (var s = 0; s < 3; s++) {
      m.confiance = 60;
      m.offres.clear();
      while (!m.saisonFinie) {
        semaineSuivante(m, r);
      }
      finDeSaison(m, r);
    }
    expect(tous.where((j) => !m.monClub.effectif!.contains(j)), isEmpty);
    expect(tous.map((j) => j.age).toSet(), {25});
  });
}
