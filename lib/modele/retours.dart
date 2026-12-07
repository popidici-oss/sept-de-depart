// Réparation des parties d'avant la version 19 : un joueur à qui le club avait trouvé un travail
// pouvait quitter le club sans raison (déménagement, mutation, montée). On le fait revenir, une fois.
import 'dart:math';
import 'joueur.dart';
import 'monde.dart';

void retrouverJoueurs(Monde m) {
  final eff = m.monClub.effectif;
  if (eff == null) return;
  final vus = <String>{};

  void revenir(Joueur j) {
    m.libres.remove(j);
    for (final c in m.clubs) {
      if (c.idx != m.moi) c.effectif?.remove(j);
    }
    final pris = eff.map((x) => x.numero).toSet();
    while (pris.contains(j.numero)) {
      j.numero = 2 + (j.numero + 1) % 90;
    }
    j
      ..emploi = true
      ..reserve = false
      ..aVendre = false
      ..moral = 75
      ..finContrat = max(j.finContrat, m.saison + 2);
    eff.add(j);
    m.message('Retour de ${j.complet}',
        '${j.complet} avait quitté le club à cause d\'une erreur du jeu, alors que le club lui avait trouvé un travail. '
        'Il est de retour dans ton effectif.');
  }

  // Les messages, du plus récent au plus ancien : arrivée avec un travail, puis départ sans raison.
  for (final (i, msg) in [...m.messages].indexed.toList()) {
    if (msg.titre == 'Nouveau club') break; // avant, j'entraînais un autre club
    if (!msg.titre.startsWith('Arrivée : ') || !(msg.texte.contains('offre un emploi') || msg.texte.contains('travail trouvé'))) continue;
    final nom = msg.titre.substring('Arrivée : '.length);
    if (!vus.add(nom) || eff.any((j) => j.complet == nom)) continue;
    final apres = m.messages.where((x) => !x.titre.startsWith('Retour de ')).take(i).toList();
    final parti = apres.any((x) =>
        x.titre == 'Mutation professionnelle : $nom' ||
        x.titre.startsWith('Nouvelle saison') &&
            (x.texte.contains('$nom déménage pour raisons personnelles') || x.texte.contains('$nom quitte le club (fin de contrat)')));
    if (!parti) continue;
    final detail = RegExp(r'\(([^,()]+(?:\([^()]*\))?), (\d+) ans\)').firstMatch(msg.texte);
    if (detail == null) continue;
    final poste = nomPoste.entries.where((e) => e.value == detail[1]!.trim()).firstOrNull?.key;
    final age = int.parse(detail[2]!) + m.saison - msg.saison;
    final connus = [
      ...m.libres,
      for (final c in m.clubs)
        if (c.idx != m.moi) ...?c.effectif,
    ].where((j) => j.complet == nom && (j.age - age).abs() <= 3).toList()
      ..sort((a, b) => (b.emploi ? 1 : 0) - (a.emploi ? 1 : 0));
    var j = connus.firstOrNull;
    if (j == null && poste != null && eff.isNotEmpty) {
      // Sa fiche n'existe plus : un joueur du même nom, au niveau du meilleur de l'équipe.
      final cible = eff.map((x) => x.note).reduce(max) + 0.5;
      final neuf = creerJoueur(Random(nom.hashCode), poste, cible, m.saison, niveauDivision: m.niveauClub(m.moi)).versJson();
      neuf
        ..['p'] = nom.split(' ').first
        ..['n'] = nom.split(' ').skip(1).join(' ')
        ..['sal'] = 0;
      j = Joueur.depuisJson(neuf);
    }
    if (j != null) revenir(j..age = age);
  }
  // Message d'arrivée ou de départ déjà effacé : un joueur sans club qui a encore un travail chez nous.
  if (!m.messages.any((x) => x.titre == 'Nouveau club')) {
    for (final j in m.libres.where((j) => j.emploi && !eff.any((x) => x.complet == j.complet)).toList()) {
      revenir(j);
    }
  }
}
