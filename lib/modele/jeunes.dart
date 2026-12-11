// Les -18 ans de mon club, les grands clubs qui viennent chercher les pépites, et le tempérament
// des joueurs, qui évolue avec le temps.
import 'dart:math';
import 'joueur.dart';
import 'club.dart';
import 'monde.dart';

// ------------------------------------------------------------------ les -18 ans

const avenirPro = 15; // potentiel à partir duquel un jeune peut viser la D2
const monteesParSaison = 4;

// Chaque club a ses -18 ans : trois nouveaux par an, à 15 ans. Ils ne sont pas sauvegardés : la même
// graine redonne toujours les mêmes, plus âgés et plus forts d'une saison à l'autre. Leur numéro
// (négatif) dit de quel club et de quelle année ils viennent.
const parAnnee = 3;
int _idJeune(int club, int annee, int k) => -(club * 10000 + annee % 1000 * 10 + k + 1);

Joueur _jeune(Monde m, Club c, int annee, int k) {
  final r = Random((c.graine ^ m.graine) * 13 + annee * 101 + k);
  final niv = m.niveauClub(c.idx), moi = c.idx == m.moi;
  final palier = c.palier(Inst.formation), resp = c.effet(Role.formation);
  final j = creerJoueur(r, ordrePostes[r.nextInt(7)], noteDuNiveau(niv) - 3.8 + palier * 0.4 + resp * 1.5 + r.nextDouble() * 1.6, annee,
      age: 15, niveauDivision: 9, pays: c.pays, id: _idJeune(c.idx, annee, k));
  // La plupart feront de bons joueurs du coin. Mais un futur pro peut naître dans n'importe quel club.
  j.potentiel = (j.note + 2 + pow(r.nextDouble(), 1.8) * (3.5 + palier * 0.6 + resp * 2)).round().clamp(j.noteEntiere, niv >= 5 ? max(j.noteEntiere, avenirPro - 1) : 20);
  final pepite = r.nextDouble() < (moi ? 0.04 : 0.004) + palier * 0.006 + resp * 0.01;
  final avenir = avenirPro + r.nextInt(3);
  if (pepite) {
    j.potentiel = max(j.potentiel, avenir);
    j.apprentissage = max(j.apprentissage, 13);
  }
  final ans = m.saison - annee;
  for (var a = 0; a < ans; a++) {
    grandir(j, r);
  }
  j
    ..age = 15 + ans
    ..salaire = 0
    ..finContrat = m.saison + 3;
  return j;
}

void grandir(Joueur j, Random r) =>
    releverJoueur(j, min(j.potentiel.toDouble(), j.note + 0.6 + r.nextDouble() * 0.8 * j.apprentissage / 12));

final _cache = <int, (Monde, int, List<Joueur>)>{};

// L'équipe de -18 ans d'un club.
List<Joueur> jeunesDe(Monde m, Club c) {
  if (c.idx == m.moi) return m.jeunes18;
  final x = _cache[c.idx];
  if (x != null && identical(x.$1, m) && x.$2 == m.saison) return x.$3..removeWhere((j) => m.jeunesPartis.contains(j.id));
  final l = [
    for (var a = m.saison - 2; a <= m.saison; a++)
      for (var k = 0; k < parAnnee; k++)
        if (!m.jeunesPartis.contains(_idJeune(c.idx, a, k))) _jeune(m, c, a, k)
  ];
  _cache[c.idx] = (m, m.saison, l);
  return l;
}

// Retrouve un -18 ans d'un autre club d'après son numéro (null : il est parti ou trop âgé).
(Joueur, Club)? jeuneDeNumero(Monde m, int id) {
  if (id >= 0 || m.jeunesPartis.contains(id)) return null;
  final club = -id ~/ 10000;
  if (club >= m.clubs.length || club == m.moi) return null;
  final j = jeunesDe(m, m.clubs[club]).where((j) => j.id == id).firstOrNull;
  return j == null ? null : (j, m.clubs[club]);
}

Club? clubDuJeune(Monde m, Joueur j) {
  final x = jeuneDeNumero(m, j.id);
  return x != null && identical(x.$1, j) ? x.$2 : null;
}

// Les jeunes d'un autre club qui ont 18 ans en fin de saison rejoignent son équipe première.
void jeunesDesAutres(Monde m, Club c, Random r) {
  bool connu(Joueur j) => m.cellule.connus.containsKey(j.id) || m.suivis.contains(j.id);
  final prets = jeunesDe(m, c).where((j) => j.age == 17).toList()
    ..shuffle(r)
    ..sort((a, b) => (connu(b) ? 1 : 0) - (connu(a) ? 1 : 0));
  final n = 1 + r.nextInt(2) + (c.palier(Inst.formation) > 2 ? 1 : 0);
  for (final (i, j) in prets.indexed) {
    if (i >= n && !connu(j)) continue;
    grandir(j, r);
    j.age = 18;
    m.jeunesPartis.add(j.id);
    c.effectif!.add(j);
  }
}

void completerJeunes(Monde m) {
  final c = m.monClub;
  final presents = {for (final j in m.jeunes18) j.id, for (final j in c.effectif ?? <Joueur>[]) j.id};
  for (var a = m.jeunes18.isEmpty ? m.saison - 2 : m.saison; a <= m.saison; a++) {
    for (var k = 0; k < parAnnee; k++) {
      final id = _idJeune(c.idx, a, k);
      if (!presents.contains(id) && !m.jeunesPartis.contains(id)) m.jeunes18.add(_jeune(m, c, a, k));
    }
  }
}

// Surclassement en équipe première, à partir de 16 ans. Rend un refus, ou null.
String? faireMonter(Monde m, Joueur j) {
  if (j.age < 16) return 'Il faut avoir 16 ans pour jouer avec les seniors.';
  if (m.monteesJeunes >= monteesParSaison) return 'Déjà $monteesParSaison jeunes montés cette saison : les -18 ans ont besoin de joueurs.';
  m.jeunes18.remove(j);
  m.jeunesPartis.add(j.id);
  m.monteesJeunes++;
  final eff = m.effectifDe(m.moi), pris = eff.map((x) => x.numero).toSet();
  var n = 20;
  while (pris.contains(n)) {
    n++;
  }
  j.numero = n;
  eff.add(j);
  if (j.potentiel >= avenirPro) m.pepites.add(j.id);
  m.message('Intégration', '${j.complet} (${j.age} ans) rejoint le groupe seniors.');
  return null;
}

// Retour d'un moins de 18 ans dans sa catégorie (il quitte l'équipe première et la réserve).
// Rend un refus, ou null.
String? renvoyerEnJeunes(Monde m, Joueur j) {
  if (j.age >= 18) return '${j.complet} a ${j.age} ans : il est trop âgé pour les -18 ans.';
  final eff = m.effectifDe(m.moi);
  if (!eff.remove(j)) return null;
  final c = m.monClub;
  c.titulaires.remove(j.id);
  c.postesTitulaires.remove(j.id);
  c.rotations.removeWhere((_, id) => id == j.id);
  c.partage.removeWhere((_, v) => v.$1 == j.id);
  c.tireurs7.removeWhere((x) => x.$1 == j.id);
  c.gardiens7.removeWhere((x) => x.$1 == j.id);
  if (c.capitaine == j.id) c.capitaine = null;
  j.reserve = false;
  m.jeunes18.add(j);
  m.message('Retour en -18 ans', '${j.complet} (${j.age} ans) retourne jouer avec les -18 ans.');
  return null;
}

void jeunesFinDeSaison(Monde m, Random r, List<String> lignes) {
  m.monteesJeunes = 0;
  m.recruesJeunes = 0;
  // Ceux qui avaient dit non partent maintenant.
  for (final s in m.sollicitations.where((s) => s.parle).toList()) {
    final j = joueurSollicite(m, s);
    if (j != null) _partir(m, j, s.club);
  }
  m.sollicitations.clear();
  m.proteges.clear();
  final prets = <Joueur>[];
  for (final j in [...m.jeunes18]) {
    grandir(j, r);
    j.age++;
    if (j.age >= 18) {
      m.jeunes18.remove(j);
      m.jeunesPartis.add(j.id);
      prets.add(j);
      if (j.potentiel >= avenirPro) m.pepites.add(j.id);
    }
  }
  m.jeunesProposes
    ..clear()
    ..addAll(prets);
  if (prets.isNotEmpty) {
    lignes.add('${prets.length > 1 ? '${prets.length} jeunes ont' : 'Un jeune a'} 18 ans et peu${prets.length > 1 ? 'vent' : 't'} passer en seniors : '
        'à toi de choisir qui intégrer (accueil).');
  }
  // Les nouveaux de 15 ans arrivent au début de la saison suivante (completerJeunes).
}

// ------------------------------------------------------------------ les grands clubs et mes pépites

class Sollicitation {
  final int joueur, club;
  int semaines;
  bool parle;
  Sollicitation(this.joueur, this.club, this.semaines, [this.parle = false]);
  List versJson() => [joueur, club, semaines, parle];
  static Sollicitation depuisJson(List j) => Sollicitation(j[0], j[1], j[2], j[3]);
}

Joueur? joueurSollicite(Monde m, Sollicitation s) =>
    [...m.jeunes18, ...m.effectifDe(m.moi)].where((j) => j.id == s.joueur).firstOrNull;

// Chance de le retenir : presque nulle tout en bas, de mieux en mieux en montant.
double chanceRetenir(int niv) => niv >= 11 ? 0.03 : niv >= 9 ? 0.06 : niv >= 8 ? 0.1 : const {7: 0.14, 6: 0.2, 5: 0.3, 4: 0.42, 3: 0.6}[niv] ?? 0.9;

void solliciterPepites(Monde m, Random r) {
  final niv = m.niveauClub(m.moi);
  for (final s in [...m.sollicitations]) {
    final j = joueurSollicite(m, s);
    if (j == null) {
      m.sollicitations.remove(s);
      continue;
    }
    if (--s.semaines > 0) continue;
    m.sollicitations.remove(s);
    _partir(m, j, s.club);
  }
  if (niv <= 2) return;
  final cibles = [
    ...m.jeunes18.where((j) => j.age >= 16 && j.potentiel >= avenirPro),
    // Un travail trouvé par le club ou un vrai contrat le protège (les offres normales restent possibles).
    ...m.effectifDe(m.moi).where((j) => m.pepites.contains(j.id) && j.age <= 21 && !j.emploi && j.salaire == 0),
  ];
  for (final j in cibles) {
    if (m.proteges.contains(j.id) || m.sollicitations.any((s) => s.joueur == j.id)) continue;
    if (r.nextDouble() >= (niv >= 9 ? 0.07 : niv >= 6 ? 0.05 : 0.03)) continue;
    final grands = [for (final c in m.clubs) if (c.pays == 'FRA' && c.idx != m.moi && m.niveauClub(c.idx) <= 2) c.idx];
    if (grands.isEmpty) return;
    final club = grands[r.nextInt(grands.length)];
    m.sollicitations.add(Sollicitation(j.id, club, 4));
    m.message('Un grand club veut ${j.complet}',
        'Le centre de formation de ${m.clubs[club].nom} a repéré ${j.complet} (${j.age} ans). Il partira dans 4 semaines si tu ne le convaincs pas, depuis l\'accueil.');
  }
}

void _partir(Monde m, Joueur j, int club) {
  final c = m.monClub;
  m.jeunes18.remove(j);
  m.jeunesPartis.add(j.id);
  c.effectif!.remove(j);
  c.titulaires.remove(j.id);
  if (c.capitaine == j.id) c.capitaine = null;
  c.tireurs7.removeWhere((x) => x.$1 == j.id);
  c.gardiens7.removeWhere((x) => x.$1 == j.id);
  j.emploi = false;
  m.pepites.remove(j.id);
  final prime = 300 + m.saison % 5 * 50;
  c.solde += prime;
  m.effectifDe(club).add(j);
  j
    ..salaire = salaireJoueur(j, m.niveauClub(club), Random(m.saison))
    ..finContrat = m.saison + 3;
  m.message('Départ : ${j.complet}', '${j.complet} rejoint le centre de formation de ${m.clubs[club].nom}. Indemnité de formation : $prime €.');
}

String retenirPepite(Monde m, Sollicitation s, Random r) {
  final j = joueurSollicite(m, s)!;
  if (s.parle) return 'Tu lui as déjà parlé.';
  s.parle = true;
  final p = chanceRetenir(m.niveauClub(m.moi)) * (j.perso == Personnalite.fidele ? 1.5 : j.perso == Personnalite.mercenaire ? 0.5 : 1) * (0.9 + m.reputationCoach / 300);
  if (r.nextDouble() < p) {
    m.sollicitations.remove(s);
    m.proteges.add(j.id);
    return '${j.complet} choisit de rester avec ses copains jusqu\'à la fin de la saison !';
  }
  return 'Sa famille et lui ont bien réfléchi : une chance pareille ne se refuse pas. ${j.complet} partira.';
}

// ------------------------------------------------------------------ le tempérament évolue

double tauxVictoires(Monde m) {
  final e = m.monEquipe;
  if (!m.place.containsKey(e)) return 0.5;
  final l = m.classement(m.pouleDe(e)).where((l) => l.equipe == e).firstOrNull;
  return l == null || l.j == 0 ? 0.5 : (l.g + l.n / 2) / l.j;
}

const _relation = 'votre longue relation l\'a fait mûrir';

// Vers quoi il peut évoluer, et pourquoi. Le travail mental prime sur la relation avec l'entraîneur.
(Personnalite, String)? _evolution(Joueur j, Programme? prog, Random r) {
  if (prog == Programme.leader && j.perso != Personnalite.leader && j.v(Attr.leadership) >= 11) {
    return (Personnalite.leader, 'le programme « Futur capitaine » a porté ses fruits');
  }
  if (prog == Programme.mental) {
    const grace = 'la préparation mentale a porté ses fruits';
    switch (j.perso) {
      case Personnalite.fragile:
        return (Personnalite.competiteur, grace);
      case Personnalite.teteBrulee || Personnalite.talentueux:
        return (Personnalite.professionnel, grace);
      case Personnalite.discret:
        return (Personnalite.competiteur, grace);
      default:
    }
  }
  return switch (j.perso) {
    Personnalite.teteBrulee => (Personnalite.competiteur, _relation),
    Personnalite.fragile => (Personnalite.discret, _relation),
    Personnalite.talentueux => (Personnalite.professionnel, _relation),
    Personnalite.mercenaire => (Personnalite.fidele, _relation),
    Personnalite.discret => ([Personnalite.bosseur, Personnalite.fidele, Personnalite.competiteur][r.nextInt(3)], _relation),
    _ => null,
  };
}

// À mi-saison et en fin de saison.
void evoluerTemperaments(Monde m, Random r, {bool fin = false}) {
  final c = m.monClub, v = tauxVictoires(m);
  for (final j in m.effectifDe(m.moi)) {
    if (fin) j.saisonsCoach++;
    final prog = c.programmes[j.id];
    final avant = j.infoP.nom;
    if (v < 0.25 && j.moral < 45 && j.perso == Personnalite.discret && r.nextDouble() < 0.05) {
      j.perso = Personnalite.fragile;
      m.message('${j.complet} a changé', 'Les défaites à répétition l\'ont atteint : $avant, il devient ${j.infoP.nom.toLowerCase()}.');
      continue;
    }
    final travail = prog == Programme.mental || prog == Programme.leader ? 0.07 : 0.0;
    final p = (min(6, j.saisonsCoach) * 0.015 * (0.4 + 1.6 * v) + travail) * (j.age <= 23 ? 1.4 : j.age >= 31 ? 0.6 : 1) * (j.moral >= 50 ? 1 : 0.4);
    if (r.nextDouble() >= p) continue;
    final e = _evolution(j, prog, r);
    if (e == null) continue;
    if (e.$2 == _relation && j.saisonsCoach < 2) continue;
    j.perso = e.$1;
    m.message('${j.complet} a changé', 'Avant : ${avant.toLowerCase()}. Maintenant : ${j.infoP.nom.toLowerCase()}. Pourquoi : ${e.$2}.');
  }
}
