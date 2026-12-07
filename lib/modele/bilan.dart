// Le bilan de mi-saison : résultats, joueurs qui progressent ou stagnent, conseils de l'adjoint.
import 'dart:math';
import 'joueur.dart';
import 'club.dart';
import 'monde.dart';
import 'departs.dart';
import 'vie.dart';

bool bilanDisponible(Monde m) =>
    m.place.containsKey(m.monEquipe) && m.semaine > 0 && m.semaine >= m.pouleDe(m.monEquipe).journees.length ~/ 2;

int gainSaison(Joueur j) => Attr.values.fold(0, (s, a) => s + j.gain(a));

List<(String, List<String>)> bilanMiSaison(Monde m) {
  final c = m.monClub, moi = m.monEquipe;
  final eff = [...m.effectifDe(m.moi)];
  final cl = m.classement(m.pouleDe(moi));
  final rang = cl.indexWhere((l) => l.equipe == moi), l = cl[rang];
  String un(num x) => x.toStringAsFixed(1).replaceAll('.', ',');
  final joues = cl.where((x) => x.j > 0).toList();
  // Mon rang dans la poule pour une moyenne par match.
  int place(double Function(Ligne) f) => joues.where((x) => f(x) > f(l)).length + 1;
  String e(int n) => n == 1 ? '1re' : '${n}e';
  final resultats = [
    '${rang == 0 ? '1er' : '${rang + 1}e'} sur ${cl.length} : ${pl(l.g, 'victoire')}, ${pl(l.n, 'nul')}, ${pl(l.p, 'défaite')}.',
    'Objectif du président : ${m.objectif}.',
    if (l.j > 0) ...[
      '${un(l.bp / l.j)} buts marqués par match (${e(place((x) => x.bp / x.j))} attaque de la poule).',
      '${un(l.bc / l.j)} buts encaissés par match (${e(place((x) => -x.bc / x.j))} défense de la poule).',
    ],
  ];
  final notes = eff.where((j) => j.matchs >= 3).toList()..sort((a, b) => b.noteMoyenne.compareTo(a.noteMoyenne));
  final progres = eff.where((j) => gainSaison(j) > 0).toList()..sort((a, b) => gainSaison(b).compareTo(gainSaison(a)));
  // Un progrès en cours, pas encore un point entier, n'est pas une stagnation.
  double rythme(Joueur j) => progresParSemaine(c, j).values.fold(0.0, (s, x) => s + x.$1 - x.$2);
  final stagnent = eff.where((j) => j.age <= 25 && gainSaison(j) <= 0 && rythme(j) < 0.3).toList();
  final baissent = eff.where((j) => j.age > 25 && gainSaison(j) < 0).toList();

  final conseils = <String>[];
  for (final d in m.departs.where((d) => !d.accepte && d.promesse == null)) {
    final j = joueurDuDepart(m, d);
    if (j != null) conseils.add('${j.complet} ${texteRaison(d.raison)} : occupe-t\'en vite.');
  }
  // Le poste le plus faible par rapport au reste de l'équipe.
  final terrain = campDe(m, m.moi).terrain;
  if (terrain.isNotEmpty) {
    final faible = terrain.entries.reduce((a, b) => a.value.noteA(a.key) <= b.value.noteA(b.key) ? a : b);
    conseils.add('Le poste le plus faible est ${nomPoste[faible.key]!.toLowerCase()} (${faible.value.complet}). Un renfort y serait le plus utile.');
  }
  for (final p in ordrePostes) {
    if (eff.where((j) => j.poste == p).length < 2) conseils.add('Personne pour remplacer ton ${nomPoste[p]!.toLowerCase()} en cas de blessure.');
  }
  if (l.j > 0 && place((x) => -x.bc / x.j) > joues.length * 0.6) {
    conseils.add('La défense encaisse trop : travaille les automatismes défensifs à l\'entraînement.');
  }
  if (l.j > 0 && place((x) => x.bp / x.j) > joues.length * 0.6) {
    conseils.add('L\'attaque marque peu : ajoute du tir et des enclenchements à l\'entraînement.');
  }
  final md = c.autoDef[c.tactique.defense] ?? 30, ma = c.autoAtt[c.tactique.style] ?? 30;
  if (md < 50) conseils.add('Ta défense ${nomSysteme[c.tactique.defense]} n\'est maîtrisée qu\'à $md %.');
  if (ma < 50) conseils.add('Ton style d\'attaque n\'est maîtrisé qu\'à $ma %.');
  final fatigues = eff.where((j) => j.disponible && j.forme < 65).toList();
  if (fatigues.length >= 3) conseils.add('${fatigues.length} joueurs sont fatigués : allège l\'entraînement ou fais tourner.');
  final tristes = eff.where((j) => j.moral < 40).toList();
  if (tristes.isNotEmpty) conseils.add('Moral bas : ${tristes.take(4).map((j) => j.complet).join(', ')}. Parle-leur ou fais-les jouer.');
  final jeunes = eff.where((j) => j.age <= 21 && j.potentiel - j.note >= 3 && j.matchs < l.j * 0.3).toList();
  if (jeunes.isNotEmpty) conseils.add('Du talent sur le banc : ${jeunes.take(3).map((j) => j.complet).join(', ')}. Donne-leur du temps de jeu.');
  final adj = c.staffDe(Role.adjoint);
  final nb = adj == null ? 2 : adj.competence >= 10 ? 8 : 5;

  return [
    ('Résultats', resultats),
    ('Les meilleurs', [
      for (final j in notes.take(3)) '${j.complet} : note ${un(j.noteMoyenne)}/10, ${j.poste == Poste.gb ? pl(j.arrets, 'arrêt') : pl(j.buts, 'but')}',
      if (notes.isEmpty) 'Pas encore assez de matchs joués.',
    ]),
    ('Ils progressent', [
      for (final j in progres.take(6)) '${j.complet} (${j.age} ans) : +${pl(gainSaison(j), 'point')}',
      if (progres.isEmpty) 'Personne pour l\'instant.',
    ]),
    ('Ils stagnent ou baissent', [
      for (final j in stagnent.take(5))
        '${j.complet} (${j.age} ans) : ${j.note >= j.potentiel ? 'a atteint son maximum' : 'progresse très lentement, essaie un autre programme individuel'}',
      for (final j in (baissent..sort((a, b) => gainSaison(a).compareTo(gainSaison(b)))).take(4)) '${j.complet} (${j.age} ans) : ${gainSaison(j)} avec l\'âge',
      if (stagnent.isEmpty && baissent.isEmpty) 'Personne.',
    ]),
    (adj == null ? 'Conseils' : 'Conseils de ${adj.complet}, ton adjoint', [
      ...conseils.take(min(nb, conseils.length)),
      if (conseils.isEmpty) 'Rien à signaler, continue comme ça.',
      if (adj == null) 'Avec un adjoint, tu aurais plus de conseils.',
    ]),
  ];
}

String pl(int n, String mot) => '$n $mot${n > 1 ? 's' : ''}';
