// La vie des petits clubs : petites annonces de joueurs qui arrivent dans la région,
// automatismes collectifs travaillés à l'entraînement, jeunes qui montent en seniors.
import 'dart:math';
import 'joueur.dart';
import 'club.dart';
import 'monde.dart';

// ------------------------------------------------------------------ petites annonces

class PetiteAnnonce {
  final Joueur j;
  final String raison;
  int semainesRestantes;
  PetiteAnnonce(this.j, this.raison, this.semainesRestantes);
  Map<String, dynamic> versJson() => {'j': j.versJson(), 'r': raison, 's': semainesRestantes};
  static PetiteAnnonce depuisJson(Map<String, dynamic> x) =>
      PetiteAnnonce(Joueur.depuisJson(x['j']), x['r'], x['s']);
}

const _villesDepart = [
  'Lille', 'Nantes', 'Rennes', 'Strasbourg', 'Toulouse', 'Bordeaux', 'Montpellier', 'Lyon',
  'Grenoble', 'Dijon', 'Rouen', 'Metz', 'Limoges', 'Clermont-Ferrand', 'Brest', 'Pau', 'Nancy',
  'Angers', 'Tours', 'Poitiers', 'Besançon', 'Reims', 'Amiens', 'Caen', 'Nîmes', 'Perpignan',
];

String _raison(Random r, String ville) {
  final d = _villesDepart[r.nextInt(_villesDepart.length)];
  return [
    'Muté par son entreprise, il quitte $d pour s\'installer près de $ville.',
    'Il vient d\'être embauché à la mairie de $ville et cherche un club.',
    'Embauché par une entreprise de la région, il arrive de $d.',
    'Il commence ses études dans la région et veut continuer à jouer.',
    'Il suit sa compagne, mutée près de $ville. Ancien joueur à $d.',
    'Il rentre au pays après quelques saisons à $d.',
    'Il vient de réussir un concours (enseignant) et est nommé dans le secteur.',
  ][r.nextInt(7)];
}

// Chaque semaine, peut-être une nouvelle annonce ; les anciennes expirent ou sont prises.
void petitesAnnonces(Monde m, Random r) {
  final niv = m.niveauClub(m.moi);
  for (final a in [...m.annonces]) {
    a.semainesRestantes--;
    if (a.semainesRestantes <= 0 || r.nextDouble() < 0.15) {
      m.annonces.remove(a);
      if (a.semainesRestantes > 0) {
        m.actualites.insert(0, '${a.j.complet}, qui cherchait un club dans la région, a signé ailleurs.');
      }
    }
  }
  final p = estPro(niv) ? 0.0 : niv <= 5 ? 0.15 : niv <= 8 ? 0.28 : 0.4;
  if (r.nextDouble() >= p || m.annonces.length >= 6) return;
  // Tout en bas : des sportifs d'autres disciplines qui se mettent au handball.
  final pReconv = niv >= 9 ? 0.4 : niv >= 6 ? 0.15 : 0.0;
  if (r.nextDouble() < pReconv) {
    final a = reconversion(m, r, niv);
    m.annonces.add(a);
    m.message('Petite annonce : ${a.j.complet}',
        '${a.raison} ${nomPoste[a.j.poste]} envisagé, ${a.j.age} ans, ${a.j.taille} cm. Onglet Recrutement.');
    return;
  }
  // Le plus souvent un joueur de notre niveau, parfois une vraie recrue venue de plus haut.
  final pepite = r.nextDouble() < 0.15;
  final nivJoueur = pepite ? max(3, niv - 2 - r.nextInt(2)) : niv + r.nextInt(3) - 1;
  final j = creerJoueur(r, ordrePostes[r.nextInt(7)], noteDuNiveau(nivJoueur), m.saison,
      age: 20 + r.nextInt(14), niveauDivision: nivJoueur);
  j.salaire = 0;
  final ville = m.monClub.ville ?? m.monClub.nom;
  final a = PetiteAnnonce(j, _raison(r, ville), 3 + r.nextInt(4));
  m.annonces.add(a);
  m.message('Petite annonce : ${j.complet}',
      '${nomPoste[j.poste]}, ${j.age} ans. ${a.raison} Il cherche un club (onglet Recrutement).');
}

// ------------------------------------------------------------------ sportifs en reconversion

// Sportifs d'autres disciplines qui veulent essayer le handball : physique marqué par leur
// sport d'origine, technique de handball à construire, mais ils apprennent vite.
const _reconversions = [
  ('basket', 'Ancien basketteur', [Poste.arg, Poste.ard, Poste.dc], [Attr.detente, Attr.passe, Attr.vision, Attr.feinte], 6),
  ('foot-gb', 'Ancien gardien de football', [Poste.gb], [Attr.reflexes, Attr.placementGb, Attr.unContreUnGb, Attr.detente], 0),
  ('foot', 'Ancien footballeur', [Poste.aig, Poste.aid], [Attr.vitesse, Attr.endurance, Attr.vision], -2),
  ('rugby', 'Ancien rugbyman', [Poste.piv], [Attr.force, Attr.combativite, Attr.def1c1, Attr.contre], 0),
  ('volley', 'Ancien volleyeur', [Poste.arg, Poste.ard], [Attr.detente, Attr.contre, Attr.puissance], 8),
  ('sprint', 'Ancien sprinteur', [Poste.aig, Poste.aid], [Attr.vitesse, Attr.detente], -3),
  ('lancer', 'Ancien lanceur (athlétisme)', [Poste.arg, Poste.ard], [Attr.puissance, Attr.force], 3),
  ('natation', 'Ancien nageur', [Poste.arg, Poste.ard, Poste.aig], [Attr.endurance, Attr.puissance, Attr.force], 2),
  ('judo', 'Ancien judoka', [Poste.piv], [Attr.force, Attr.def1c1, Attr.combativite, Attr.sangFroid], -3),
];

const _techniqueHand = [Attr.precision, Attr.passe, Attr.feinte, Attr.septMetres, Attr.placement, Attr.interception];

PetiteAnnonce reconversion(Monde m, Random r, int niv) {
  final (_, parcours, postes, forces, tailleBonus) = _reconversions[r.nextInt(_reconversions.length)];
  final p = postes[r.nextInt(postes.length)];
  final j = creerJoueur(r, p, noteDuNiveau(niv) - 0.5, m.saison, age: 19 + r.nextInt(12), niveauDivision: 13);
  for (final a in forces) {
    j.a[a.index] = (j.a[a.index] + 4 + r.nextInt(3)).clamp(1, 20);
  }
  for (final a in _techniqueHand) {
    if (p == Poste.gb && a != Attr.passe) continue;
    j.a[a.index] = (j.a[a.index] - 3 - r.nextInt(3)).clamp(1, 20);
  }
  j.taille += tailleBonus;
  j.apprentissage = max(j.apprentissage, 12 + r.nextInt(7));
  j.potentiel = (j.note + 3 + r.nextDouble() * 5).round().clamp(j.noteEntiere, 20);
  j.salaire = 0;
  j.parcours = parcours;
  final sport = parcours.replaceFirst('Ancien ', '').replaceFirst('ancien ', '');
  final raison = [
    '$parcours, il a arrêté et veut découvrir le handball.',
    '$parcours : une blessure l\'a éloigné de son sport, il cherche un nouveau défi.',
    'Après des années comme ${sport.toLowerCase()}, il a envie d\'un sport collectif en salle.',
  ][r.nextInt(3)];
  return PetiteAnnonce(j, raison, 3 + r.nextInt(4));
}

bool estAnnonce(Monde m, Joueur j) => m.annonces.any((a) => identical(a.j, j));

// ------------------------------------------------------------------ automatismes collectifs

// Poids du collectif selon le niveau : énorme en bas, modeste chez les pros.
double poidsCollectif(int niveau) => niveau >= 9
    ? 1.0
    : niveau >= 6
        ? 0.75
        : niveau >= 3
            ? 0.5
            : 0.3;

// Maîtrise de base des clubs gérés par l'ordinateur.
int maitriseDeBase(int niveau, int graine) =>
    (const {1: 85, 2: 80, 3: 72, 4: 66, 5: 60, 6: 55, 7: 50, 8: 46}[niveau] ?? 40) + graine % 15 - 7;

void travailTactique(Club c, {required bool match}) {
  final adj = c.effet(Role.adjoint);
  final gain = switch (c.theme) {
        Seance.tactique => 3.0,
        Seance.equilibre => 1.0,
        _ => 0.4,
      } *
      (0.6 + adj * 0.8);
  // Plus un système est maîtrisé, plus il est long de progresser encore.
  int monte(int v) => (v + (gain + (match ? 1 : 0)) * (1 - v / 115)).round().clamp(15, 100);
  int oublie(int v) => (v - (v > 40 ? 0.4 : 0.15)).floor().clamp(15, 100);
  for (final s in Systeme.values) {
    final v = c.autoDef[s] ?? 30;
    c.autoDef[s] = s == c.tactique.defense ? monte(v) : oublie(v);
  }
  for (final s in Style.values) {
    final v = c.autoAtt[s] ?? 30;
    c.autoAtt[s] = s == c.tactique.style ? monte(v) : oublie(v);
  }
}

// ------------------------------------------------------------------ jeunes qui montent

void jeunesQuiMontent(Monde m, Club c, int niv, Random r, List<String> lignes) {
  final palier = c.palier(Inst.formation);
  final resp = c.effet(Role.formation);
  // Même un petit club a sa section de -18 ans : un ou deux jeunes chaque saison.
  final nb = 1 + r.nextInt(2) + palier + (resp > 0 ? 1 : 0);
  for (var i = 0; i < min(nb, 6); i++) {
    final p = ordrePostes[r.nextInt(7)];
    final qualite = noteDuNiveau(niv) - 3.0 + palier * 0.5 + resp * 2 + r.nextDouble() * 2.2;
    final j = creerJoueur(r, p, qualite, m.saison + 1, age: 17 + r.nextInt(2), niveauDivision: 9);
    j.potentiel = (j.note + 3 + r.nextDouble() * (4 + palier + resp * 4)).round().clamp(j.noteEntiere, 20);
    j.salaire = 0;
    j.finContrat = m.saison + 3;
    if (c.idx == m.moi) {
      m.jeunesProposes.add(j);
    } else {
      c.effectif!.add(j);
    }
  }
  if (c.idx == m.moi && m.jeunesProposes.isNotEmpty) {
    lignes.add('${pluralJeunes(m.jeunesProposes.length)} de -18 ans arrivent en âge de jouer en seniors : '
        'à toi de choisir qui intégrer (accueil).');
  }
}

String pluralJeunes(int n) => n > 1 ? '$n jeunes' : 'Un jeune';
