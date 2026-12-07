// Les joueurs qui pensent partir préviennent : on peut les retenir (discussion, travail, promesse
// de temps de jeu). Plus aucun amateur ne quitte le club sans avertissement.
import 'dart:math';
import 'joueur.dart';
import 'club.dart';
import 'monde.dart';
import 'transferts.dart';

enum RaisonDepart { demenagement, mutation, tempsDeJeu, ambiance, ambition } // sauvegarde par numéro

class Depart {
  final int joueur;
  final RaisonDepart raison;
  final int echeance; // semaine du départ (mutation) ; 0 : fin de saison
  bool parle; // la discussion a déjà eu lieu
  bool accepte; // je le laisse partir
  (int, int)? promesse; // temps de jeu promis : (mes matchs joués, ses matchs) à ce moment-là
  Depart(this.joueur, this.raison, {this.echeance = 0, this.parle = false, this.accepte = false, this.promesse});
  List versJson() => [joueur, raison.index, echeance, parle, accepte, promesse?.$1, promesse?.$2];
  static Depart depuisJson(List j) => Depart(j[0], RaisonDepart.values[j[1]],
      echeance: j[2], parle: j[3], accepte: j[4], promesse: j[5] == null ? null : (j[5], j[6]));
}

Joueur? joueurDuDepart(Monde m, Depart d) => m.effectifDe(m.moi).where((j) => j.id == d.joueur).firstOrNull;

String texteRaison(RaisonDepart r) => switch (r) {
      RaisonDepart.demenagement => 'envisage de déménager pour son travail',
      RaisonDepart.mutation => 'va être muté loin d\'ici par son employeur',
      RaisonDepart.tempsDeJeu => 'trouve qu\'il ne joue pas assez',
      RaisonDepart.ambiance => 'ne se sent plus bien au club',
      RaisonDepart.ambition => 'se verrait bien jouer plus haut',
    };

int _mesMatchs(Monde m) => m.place.containsKey(m.monEquipe)
    ? m.pouleDe(m.monEquipe).journees.expand((j) => j).where((r) => r.concerne(m.monEquipe) && r.jouee).length
    : 0;

// Un amateur sans travail trouvé par le club peut partir ; un salarié est tenu par son contrat.
bool _libreDePartir(Monde m, Joueur j) => !j.emploi && (m.niveauClub(m.moi) >= 6 || j.salaire == 0);

// Deux tours de table par saison (60 % et 85 % du championnat).
void annoncerDeparts(Monde m, Random r) {
  if (!m.place.containsKey(m.monEquipe)) return;
  final n = m.pouleDe(m.monEquipe).journees.length;
  final tour = m.semaine >= n * 0.85 ? 2 : m.semaine >= n * 0.6 ? 1 : 0;
  if (tour <= m.toursDeparts || m.saisonFinie) return;
  final premier = m.toursDeparts == 0;
  m.toursDeparts = tour;
  final joues = _mesMatchs(m);
  final nouveaux = <String>[];
  for (final j in m.effectifDe(m.moi)) {
    if (!_libreDePartir(m, j) || m.departs.any((d) => d.joueur == j.id)) continue;
    final banc = !j.reserve && j.disponible && j.matchs < joues * 0.4;
    final malheureux = j.moral < 40;
    final p = malheureux ? 0.35 : !premier ? 0.0 : banc ? 0.09 : 0.06;
    if (r.nextDouble() >= p * (1 - j.infoP.fidelite)) continue;
    final raison = banc
        ? RaisonDepart.tempsDeJeu
        : malheureux
            ? RaisonDepart.ambiance
            : j.note > noteDuNiveau(m.niveauClub(m.moi)) + 1.5 && r.nextBool()
                ? RaisonDepart.ambition
                : RaisonDepart.demenagement;
    m.departs.add(Depart(j.id, raison));
    nouveaux.add('${j.complet} ${texteRaison(raison)}.');
  }
  if (nouveaux.isNotEmpty) {
    m.message('Ils pensent à partir', '${nouveaux.join('\n')}\n\nDepuis l\'accueil, essaie de les retenir avant la fin de la saison.');
  }
}

// Une mutation : il prévient trois semaines avant.
void annoncerMutation(Monde m, Joueur j) {
  if (m.departs.any((d) => d.joueur == j.id)) return;
  m.departs.add(Depart(j.id, RaisonDepart.mutation, echeance: m.semaine + 3));
  m.message('${j.complet} risque de partir', '${j.complet} ${texteRaison(RaisonDepart.mutation)}. '
      'Il te reste trois semaines : depuis l\'accueil, trouve-lui un travail ici ou parle-lui.');
}

void _retirer(Monde m, Joueur j) {
  final c = m.monClub;
  liberer(m, j);
  if (c.capitaine == j.id) c.capitaine = null;
  c.tireurs7.removeWhere((x) => x.$1 == j.id);
  c.gardiens7.removeWhere((x) => x.$1 == j.id);
}

void departsDeLaSemaine(Monde m) {
  m.departs.removeWhere((d) => joueurDuDepart(m, d) == null);
  for (final d in m.departs.where((d) => d.echeance > 0 && d.echeance <= m.semaine).toList()) {
    final j = joueurDuDepart(m, d)!;
    m.departs.remove(d);
    if (j.emploi) continue;
    _retirer(m, j);
    m.message('Départ : ${j.complet}', '${j.complet} est muté par son employeur et quitte le club, comme annoncé.');
  }
}

bool promesseTenue(Monde m, Depart d, Joueur j) {
  final p = d.promesse;
  if (p == null) return false;
  final depuis = _mesMatchs(m) - p.$1;
  return !j.disponible || depuis <= 0 || j.matchs - p.$2 >= depuis * 0.6;
}

// En fin de saison, avant la remise à zéro des statistiques.
void departsFinDeSaison(Monde m, List<String> lignes) {
  for (final d in [...m.departs]) {
    final j = joueurDuDepart(m, d);
    if (j == null || j.emploi) continue;
    if (d.promesse != null && promesseTenue(m, d, j)) {
      lignes.add('${j.complet} a eu le temps de jeu promis : il reste.');
      continue;
    }
    _retirer(m, j);
    lignes.add('${j.complet} quitte le club : il ${texteRaison(d.raison)}'
        '${d.promesse != null ? ', et le temps de jeu promis n\'est pas venu' : ''}.');
  }
  m.departs.clear();
  m.toursDeparts = 0;
}

// ------------------------------------------------------------------ le retenir

bool peutPromettre(Depart d) =>
    d.promesse == null && d.raison != RaisonDepart.mutation && d.raison != RaisonDepart.demenagement;

String retenirParDiscussion(Monde m, Depart d, Random r) {
  final j = joueurDuDepart(m, d)!;
  if (d.parle) return 'Tu lui as déjà parlé.';
  d.parle = true;
  final chance = 0.45 +
      switch (j.perso) {
        Personnalite.fidele => 0.3,
        Personnalite.leader || Personnalite.professionnel => 0.1,
        Personnalite.mercenaire => -0.25,
        Personnalite.talentueux || Personnalite.teteBrulee => -0.1,
        _ => 0.0,
      } +
      (j.moral - 50) / 200 + m.reputationCoach / 400 - (d.raison == RaisonDepart.mutation ? 0.25 : 0);
  if (r.nextDouble() < chance) {
    m.departs.remove(d);
    j.moral = min(100, j.moral + 8);
    return '${j.complet} est touché par tes mots : il reste au club !';
  }
  return '${j.complet} t\'a écouté, mais il n\'a pas changé d\'avis. Il faudra autre chose que des mots.';
}

String retenirParTravail(Monde m, Depart d, String employeur) {
  final j = joueurDuDepart(m, d)!;
  if (!placesEmploi(m).containsKey(employeur)) return 'Ce partenaire n\'a plus de place.';
  j
    ..emploi = true
    ..employeur = employeur
    ..moral = min(100, j.moral + 10);
  m.departs.remove(d);
  return '${j.complet} accepte le travail (${nomEmployeur(employeur)}) et reste au club !';
}

String promettreTempsDeJeu(Monde m, Depart d) {
  final j = joueurDuDepart(m, d)!;
  d.promesse = (_mesMatchs(m), j.matchs);
  j.moral = min(100, j.moral + 10);
  return '${j.complet} te fait confiance. Fais-le jouer au moins 6 matchs sur 10 d\'ici la fin de la saison, sinon il partira.';
}
