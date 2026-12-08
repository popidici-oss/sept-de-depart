// Transferts et contrats.
//
// Règle de base : un joueur qui n'est pas salarié à plein temps (tout le monde sous la
// Division 2 Pro) ne déménage loin que si le club lui trouve un EMPLOI hors handball,
// grâce à un de ses partenaires. Sans emploi, il ne rejoint qu'un club proche de chez lui.
import 'dart:math';
import 'joueur.dart';
import 'club.dart';
import 'monde.dart';
import 'extras.dart';
import 'amateurs.dart';
import 'cellule.dart';
import 'jeunes.dart';

const distanceSansEmploi = 50.0; // km

double distanceKm(double la1, double lo1, double la2, double lo2) {
  const rt = 6371.0;
  double rad(double d) => d * pi / 180;
  final dla = rad(la2 - la1), dlo = rad(lo2 - lo1);
  final a = pow(sin(dla / 2), 2) + cos(rad(la1)) * cos(rad(la2)) * pow(sin(dlo / 2), 2);
  return 2 * rt * asin(sqrt(a));
}

// Où habite un joueur : chez son club, ou (s'il est libre) là où il a été créé.
(double, double) domicile(Monde m, Joueur j) {
  if (estAnnonce(m, j)) return (m.monClub.lat, m.monClub.lon); // il arrive dans la région
  final libre = clubDe(m, j);
  if (libre == null && (j.parcours ?? '').startsWith('Repéré à l')) return (m.monClub.lat, m.monClub.lon + 12); // à l'étranger
  final c = libre ?? m.clubs[j.id % m.clubs.length]; // libre : un club « d'origine »
  return (c.lat, c.lon);
}

Club? clubDe(Monde m, Joueur j) {
  for (final c in m.clubs) {
    if (c.effectif?.contains(j) ?? false) return c;
  }
  for (final e in _apercus.entries) {
    if (e.value.contains(j)) return m.clubs[e.key];
  }
  return clubDuJeune(m, j);
}

// Les partenaires qui ont encore une place, et combien. Un joueur embauché chez un partenaire
// parti depuis garde son travail, sans prendre la place d'un autre.
Map<String, int> placesEmploi(Monde m) {
  final c = m.monClub;
  if (!pleinTemps(m.niveauClub(m.moi)) && !c.sponsors.any((s) => s.nom == nomMairie)) {
    c.sponsors.add(emploiMairie(m.saison));
  }
  final places = <String, int>{};
  for (final s in c.sponsors) {
    if (s.emplois > 0) places[s.nom] = (places[s.nom] ?? 0) + s.emplois;
  }
  final employes = (c.effectif ?? <Joueur>[]).where((j) => j.emploi).toList();
  for (final j in employes) {
    if (places.containsKey(j.employeur)) places[j.employeur!] = places[j.employeur]! - 1;
  }
  // Anciennes parties : l'employeur n'était pas noté.
  for (final j in employes.where((j) => j.employeur == null)) {
    final libre = places.keys.where((k) => places[k]! > 0).firstOrNull;
    j.employeur = libre ?? 'Ancien partenaire';
    if (libre != null) places[libre] = places[libre]! - 1;
  }
  places.removeWhere((_, n) => n <= 0);
  return places;
}

int emploisLibres(Monde m) => placesEmploi(m).values.fold(0, (a, b) => a + b);

String nomEmployeur(String e) => e == nomMairie ? 'Mairie' : e;

class Proposition {
  final int salaire; // par mois
  final int annees;
  final String? employeur; // le partenaire qui lui offre un travail
  bool get emploi => employeur != null;
  final int indemnite; // somme versée à son club
  Proposition(this.salaire, this.annees, this.employeur, this.indemnite);
}

class Reponse {
  final bool accepte;
  final String raison;
  final int? salaireDemande;
  Reponse(this.accepte, this.raison, [this.salaireDemande]);
}

// Salaire que le joueur demande pour venir dans mon club.
int salaireDemande(Monde m, Joueur j) {
  final niv = m.niveauClub(m.moi);
  final base = salaireJoueur(j, niv, Random(j.id));
  final perso = switch (j.perso) {
    Personnalite.mercenaire => 1.4,
    Personnalite.fidele => 0.85,
    Personnalite.talentueux => 1.15,
    _ => 1.0,
  };
  return (base * perso).round() ~/ 10 * 10;
}

// Indemnité réclamée par le club du joueur (0 pour un joueur libre ou un amateur).
int indemniteDemandee(Monde m, Joueur j) {
  final c = clubDe(m, j);
  if (c == null) return 0;
  final niv = m.niveauClub(c.idx);
  if (niv >= 5 || j.age < 18) return 150; // frais de mutation d'un amateur
  return j.valeur(niv);
}

Reponse evaluer(Monde m, Joueur j, Proposition p) {
  final monNiv = m.niveauClub(m.moi);
  final club = clubDe(m, j);
  // Un joueur libre vise les clubs de sa valeur.
  final valeur = niveauDeNote(j.note), sonNiv = club == null ? valeur + 1 : m.niveauClub(club.idx);
  final (la, lo) = domicile(m, j);
  final dist = distanceKm(la, lo, m.monClub.lat, m.monClub.lon);
  final plein = pleinTemps(monNiv);
  // Un mineur reste près de ses parents, sauf pour un club qui a un vrai centre de formation.
  if (j.age < 18) {
    if (dist > 40 && monNiv > 3) return Reponse(false, 'Il a ${j.age} ans et habite à ${dist.round()} km : ses parents refusent.');
    if (sonNiv < monNiv) return Reponse(false, 'Son club joue plus haut : il préfère y rester.');
    if (m.recruesJeunes >= 3) return Reponse(false, 'Déjà 3 jeunes recrutés ailleurs cette saison : la ligue n\'en accepte pas plus.');
    if ((j.id.abs() ~/ 7 + m.saison) % 5 < 2) return Reponse(false, 'Il préfère rester avec ses copains cette saison.');
    if (p.indemnite < 150) return Reponse(false, 'Les frais de mutation sont de 150 €.');
    return Reponse(true, 'Ses parents sont d\'accord : il rejoint tes -18 ans.');
  }
  // 1. Distance : un amateur ne traverse pas la France sans travail.
  if (!plein && dist > distanceSansEmploi && !p.emploi) {
    return Reponse(false,
        'Il habite à ${dist.round()} km. Sans emploi sur place, il ne peut pas déménager.');
  }
  if (!plein && p.emploi && !placesEmploi(m).containsKey(p.employeur)) {
    return Reponse(false, 'Ce partenaire n\'a plus d\'emploi à proposer.');
  }
  // Joueur d'une petite annonce : il cherche un club près de son nouveau domicile.
  if (estAnnonce(m, j)) {
    final dem = pleinTemps(monNiv) ? salaireDemande(m, j) : 0;
    if (p.salaire < dem * 0.9) return Reponse(false, 'Il demande au moins $dem € par mois.', dem);
    return Reponse(true, 'Il est ravi de trouver un club près de chez lui !');
  }
  // 2. Niveau : on ne descend pas de plusieurs divisions (sauf pour un vrai projet de vie).
  // Un emploi sur place le décide à descendre un peu plus, pas à gâcher sa carrière.
  final projet = p.emploi && dist > distanceSansEmploi ? 2 : 0;
  if (monNiv > sonNiv + 1 + projet || (j.age < 33 && monNiv > valeur + 3 + projet)) {
    return Reponse(false, club == null ? 'Il vaut mieux que cette division et attend un club plus haut.' : 'Il joue plus haut et ne veut pas descendre aussi bas.');
  }
  // 3. Hors période de mutations, un joueur sous contrat ne peut pas bouger.
  if (club != null && j.salaire > 0 && !fenetreOuverte(m)) {
    return Reponse(false, 'Il est sous contrat et la période de mutations est fermée.');
  }
  // 4. Son club le laisse-t-il partir ?
  final indem = indemniteDemandee(m, j);
  if (p.indemnite < indem) {
    return Reponse(false, 'Son club réclame au moins $indem € pour le laisser partir.');
  }
  // 4. Le salaire.
  final demande = salaireDemande(m, j);
  if (p.salaire < demande * 0.9) {
    return Reponse(false, 'Il demande au moins $demande € par mois.', demande);
  }
  // 5. Le temps de jeu, pour les ambitieux.
  final eff = m.effectifDe(m.moi);
  final meilleurs = eff.where((x) => x.poste == j.poste).map((x) => x.note).fold(0.0, max);
  final ambitieux = j.perso == Personnalite.mercenaire ||
      j.perso == Personnalite.talentueux ||
      j.perso == Personnalite.competiteur;
  if (ambitieux && j.note < meilleurs - 1.5 && j.age > 21) {
    return Reponse(false, 'Il veut être titulaire, et il ne le serait pas chez vous.');
  }
  return Reponse(true, 'Il accepte votre proposition !');
}

// Conclut le transfert (après une réponse positive).
void signer(Monde m, Joueur j, Proposition p) {
  final ancien = clubDe(m, j);
  ancien?.effectif?.remove(j);
  m.libres.remove(j);
  m.annonces.removeWhere((a) => identical(a.j, j));
  if (ancien != null) {
    ancien.solde += p.indemnite;
    ancien.titulaires.remove(j.id);
  }
  final c = m.monClub;
  c.solde -= p.indemnite;
  j.salaire = p.salaire;
  j.finContrat = m.saison + p.annees;
  j.emploi = p.emploi && !pleinTemps(m.niveauClub(m.moi));
  j.employeur = j.emploi ? p.employeur : null;
  j.moral = 75;
  final pris = m.effectifDe(m.moi).map((x) => x.numero).toSet();
  var n = j.numero;
  while (pris.contains(n)) {
    n = 2 + (n + 1) % 40;
  }
  j.numero = n;
  if (j.id < 0) m.jeunesPartis.add(j.id);
  if (j.age < 18) {
    m.jeunes18.add(j);
    m.recruesJeunes++;
    j
      ..salaire = 0
      ..emploi = false;
    m.message('Nouveau jeune : ${j.complet}', '${j.complet} (${nomPoste[j.poste]}, ${j.age} ans) rejoint tes -18 ans.');
    return;
  }
  c.effectif!.add(j);
  c.cohesion = (c.cohesion - 8).clamp(0, 100);
  m.message('Arrivée : ${j.complet}',
      '${j.complet} (${nomPoste[j.poste]}, ${j.age} ans) rejoint le club'
      '${j.emploi ? ' ; travail trouvé par le club : ${nomEmployeur(j.employeur!)}' : ''}.');
}

void liberer(Monde m, Joueur j) {
  final c = m.monClub;
  c.effectif!.remove(j);
  c.titulaires.remove(j.id);
  j.emploi = false;
  m.libres.add(j);
}

// Prolongation : le joueur accepte si le salaire convient (les fidèles sont arrangeants).
Reponse prolonger(Monde m, Joueur j, int salaire, int annees) {
  final demande = (salaireDemande(m, j) * (j.perso == Personnalite.fidele ? 0.8 : 1)).round();
  if (salaire < demande * 0.9) return Reponse(false, 'Il demande au moins $demande € par mois.', demande);
  if (j.moral < 25) return Reponse(false, 'Il n\'est pas heureux au club et refuse de prolonger.');
  j.salaire = salaire;
  j.finContrat = m.saison + annees;
  return Reponse(true, '${j.complet} prolonge jusqu\'en ${j.finContrat + 1}.');
}

// Recherche parmi les joueurs que je connais (voir cellule.dart) : les libres, et les effectifs des clubs d'une zone
// (fabriqués à la volée, sans être sauvegardés tant qu'on ne les touche pas).
List<(Joueur, Club?)> rechercher(Monde m,
    {Poste? poste, int? ligue, int? niveauMax, int? ageMax, double? noteMin, bool libresSeulement = false,
    bool? etrangers}) {
  final res = <(Joueur, Club?)>[];
  bool garde(Joueur j) =>
      (poste == null || j.poste == poste) &&
      (ageMax == null || j.age <= ageMax) &&
      (noteMin == null || j.note >= noteMin);
  for (final j in m.libres) {
    if (garde(j) && joueurConnu(m, j, null)) res.add((j, null));
  }
  if (!libresSeulement) {
    for (final c in m.clubs) {
      if (c.idx == m.moi || (c.effectif == null && !clubConnu(m, c))) continue;
      if (ligue != null && c.ligue != ligue) continue;
      if (etrangers != null && (c.pays != 'FRA') != etrangers) continue;
      final niv = m.niveauClub(c.idx);
      if (niveauMax != null && niv < niveauMax) continue;
      final eff = c.effectif ?? _apercu(m, c);
      for (final j in eff) {
        if (garde(j) && joueurConnu(m, j, c)) res.add((j, c));
      }
    }
  }
  return res;
}

final _apercus = <int, List<Joueur>>{};

// Effectif « aperçu » d'un club jamais touché : le même à chaque fois (même graine).
List<Joueur> _apercu(Monde m, Club c) => _apercus.putIfAbsent(c.idx, () {
      final niv = m.niveauClub(c.idx);
      final e1 = m.equipes.indexWhere((e) => e.club == c.idx && e.numero == 1);
      final base = e1 >= 0 ? m.equipes[e1].force : noteDuNiveau(niv);
      return genererEffectif(Random(c.graine), base, niv, m.saison, c);
    });

List<Joueur> effectifVisible(Monde m, Club c) => c.effectif ?? _apercu(m, c);

// Quand on veut recruter un joueur d'un club « aperçu », le club devient réel.
void toucher(Monde m, Club c) {
  if (c.effectif == null) {
    c.effectif = _apercus.remove(c.idx) ?? m.effectifDe(c.idx);
  }
}

void viderApercus() => _apercus.clear();

List<(Joueur, Club?)> listeDeSuivi(Monde m) => [
      for (final j in m.libres) if (m.suivis.contains(j.id)) (j, null),
      for (final c in m.clubs)
        if (c.idx != m.moi) for (final j in c.effectif ?? _apercus[c.idx] ?? <Joueur>[]) if (m.suivis.contains(j.id)) (j, c),
    ];

// Joueurs repérés par mes recruteurs.
List<(Joueur, Club?)> joueursReperes(Monde m) => [
      for (final id in m.cellule.connus.keys) if (jeuneDeNumero(m, id) != null) jeuneDeNumero(m, id)!,
      for (final j in m.libres) if (m.cellule.connus.containsKey(j.id)) (j, null),
      for (final c in m.clubs)
        if (c.idx != m.moi) for (final j in c.effectif ?? <Joueur>[]) if (m.cellule.connus.containsKey(j.id)) (j, c),
    ];

// Imprécision de ce que je sais d'un joueur : 0 (parfaitement connu) à 3.
int flou(Monde m, Joueur j) {
  if (m.monClub.effectif?.contains(j) ?? false) return 0;
  if (m.jeunes18.contains(j) || m.jeunesProposes.contains(j)) return 0;
  final f = m.cellule.connus[j.id] ?? 2;
  return m.suivis.contains(j.id) ? max(0, f - 1) : f;
}
