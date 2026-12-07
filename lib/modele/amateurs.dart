// La vie des petits clubs : petites annonces de joueurs qui arrivent dans la région,
// automatismes collectifs travaillés à l'entraînement, jeunes qui montent en seniors.
import 'dart:math';
import 'joueur.dart';
import 'club.dart';
import 'monde.dart';
import 'transferts.dart' show distanceKm;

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
  if (r.nextDouble() < partReconversions(niv)) {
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

// Sportifs d'autres disciplines (ou anciens handballeurs) qui veulent (re)jouer au handball.
// Chaque sport laisse un profil : quelques qualités fortes, d'autres quasi nulles.
class Reconversion {
  final String parcours;
  final List<Poste> postes;
  final List<Attr> forts, nuls;
  final int bonusTaille;
  const Reconversion(this.parcours, this.postes, this.forts, this.nuls, this.bonusTaille);
}

const reconversions = [
  Reconversion('Ancien basketteur', [Poste.arg, Poste.ard, Poste.dc, Poste.def],
      [Attr.detente, Attr.passe, Attr.vision, Attr.feinte, Attr.creativite], [Attr.septMetres, Attr.placement, Attr.def1c1], 6),
  Reconversion('Ancien gardien de football', [Poste.gb],
      [Attr.reflexes, Attr.placementGb, Attr.unContreUnGb, Attr.detente],
      [Attr.precision, Attr.puissance, Attr.feinte, Attr.septMetres, Attr.contre, Attr.interception, Attr.relance], 0),
  Reconversion('Ancien footballeur', [Poste.aig, Poste.aid, Poste.def],
      [Attr.vitesse, Attr.endurance, Attr.vision], [Attr.precision, Attr.puissance, Attr.detente, Attr.contre, Attr.septMetres, Attr.feinte], -2),
  Reconversion('Ancien rugbyman', [Poste.def, Poste.def, Poste.piv],
      [Attr.force, Attr.combativite, Attr.def1c1, Attr.endurance], [Attr.precision, Attr.feinte, Attr.septMetres, Attr.detente, Attr.creativite, Attr.passe], 0),
  Reconversion('Ancien volleyeur', [Poste.arg, Poste.ard, Poste.def],
      [Attr.detente, Attr.contre, Attr.puissance, Attr.placement], [Attr.septMetres, Attr.feinte, Attr.def1c1, Attr.passe], 8),
  Reconversion('Ancien sprinteur', [Poste.aig, Poste.aid],
      [Attr.vitesse, Attr.detente], [Attr.precision, Attr.passe, Attr.feinte, Attr.septMetres, Attr.contre, Attr.def1c1, Attr.placement, Attr.vision, Attr.creativite], -3),
  Reconversion('Ancien lanceur (athlétisme)', [Poste.arg, Poste.ard, Poste.def],
      [Attr.puissance, Attr.force], [Attr.precision, Attr.feinte, Attr.passe, Attr.septMetres, Attr.vision, Attr.def1c1, Attr.creativite], 3),
  Reconversion('Ancien nageur', [Poste.def, Poste.arg],
      [Attr.endurance, Attr.puissance, Attr.force], [Attr.precision, Attr.feinte, Attr.passe, Attr.detente, Attr.septMetres, Attr.def1c1, Attr.contre, Attr.creativite], 2),
  Reconversion('Ancien judoka', [Poste.def, Poste.def, Poste.piv],
      [Attr.force, Attr.def1c1, Attr.combativite, Attr.sangFroid], [Attr.precision, Attr.passe, Attr.feinte, Attr.septMetres, Attr.detente, Attr.creativite, Attr.vision], -3),
  Reconversion('Ancien handballeur', [Poste.gb, Poste.aig, Poste.arg, Poste.dc, Poste.ard, Poste.aid, Poste.piv],
      [], [], 0),
];

// Part des reconversions parmi les joueurs qui cherchent un club : environ 10 % tout en bas,
// en baissant régulièrement jusqu'à 2 % au plus haut niveau.
double partReconversions(int niveau) => 0.02 + 0.08 * (niveau.clamp(1, 13) - 1) / 12;

PetiteAnnonce reconversion(Monde m, Random r, int niv) {
  final rc = reconversions[r.nextInt(reconversions.length)];
  final p = rc.postes[r.nextInt(rc.postes.length)];
  if (rc.parcours == 'Ancien handballeur') {
    // Il a joué plus haut il y a quelques années ; le physique a baissé, pas la technique.
    final age = 27 + r.nextInt(11);
    final ancienNiv = max(3, niv - 1 - r.nextInt(4));
    final j = creerJoueur(r, p, noteDuNiveau(ancienNiv), m.saison, age: age, niveauDivision: 13);
    for (final a in [Attr.vitesse, Attr.endurance, Attr.detente, Attr.force]) {
      j.a[a.index] = (j.a[a.index] - 2 - r.nextInt(4)).clamp(1, 20);
    }
    j.potentiel = (j.note + 1 + r.nextDouble() * 2).round().clamp(j.noteEntiere, 20); // il retrouve vite des sensations
    j.salaire = 0;
    j.parcours = 'Ancien handballeur (niveau $ancienNiv)';
    final raison = [
      'Ancien joueur de niveau $ancienNiv, il a arrêté quelques années et veut reprendre.',
      'Après une pause pour raisons professionnelles, cet ancien handballeur cherche un club pour rejouer.',
    ][r.nextInt(2)];
    return PetiteAnnonce(j, raison, 3 + r.nextInt(4));
  }
  final age = 19 + r.nextInt(12);
  final j = creerJoueur(r, p, noteDuNiveau(niv) - 1, m.saison, age: age, niveauDivision: 13);
  // Qualités forcées par le sport d'origine…
  for (final a in rc.forts) {
    j.a[a.index] = (noteDuNiveau(niv) + 4 + r.nextInt(4)).round().clamp(1, 20);
  }
  // … et ce que ce sport n'a jamais travaillé : presque rien.
  for (final a in rc.nuls) {
    j.a[a.index] = 1 + r.nextInt(2);
  }
  j.taille += rc.bonusTaille;
  j.apprentissage = max(j.apprentissage, 11 + r.nextInt(8));
  // Marge de progression : réelle chez les jeunes, faible passé 27 ans.
  final marge = age <= 21
      ? 4 + r.nextDouble() * 4
      : age <= 25
          ? 2.5 + r.nextDouble() * 3
          : age <= 28
              ? 1 + r.nextDouble() * 2
              : r.nextDouble() * 1.5;
  j.potentiel = (j.note + marge).round().clamp(j.noteEntiere, 20);
  j.salaire = 0;
  j.parcours = rc.parcours;
  final sport = rc.parcours.replaceFirst('Ancien ', '');
  final raison = [
    '${rc.parcours}, il a arrêté et veut découvrir le handball.',
    '${rc.parcours} : une blessure l\'a éloigné de son sport, il cherche un nouveau défi.',
    'Après des années comme $sport, il a envie d\'un sport collectif en salle.',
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
  double gain(Seance systeme) {
    var g = 0.0;
    for (final s in c.semaineType) {
      g += s == systeme
          ? 5.0
          : switch (s) { Seance.tactique => 3.0, Seance.opposition => 2.0, Seance.equilibre => 1.0, _ => 0.4 };
    }
    return g / c.semaineType.length * (0.6 + adj * 0.8);
  }

  final gainDef = gain(Seance.automatismesDef), gainAtt = gain(Seance.automatismesAtt);
  // Plus un système est maîtrisé, plus il est long de progresser encore.
  int monte(int v, double gain) => (v + (gain + (match ? 1 : 0)) * (1 - v / 115)).round().clamp(15, 100);
  int oublie(int v) => (v - (v > 40 ? 0.4 : 0.15)).floor().clamp(15, 100);
  for (final s in Systeme.values) {
    final v = c.autoDef[s] ?? 30;
    c.autoDef[s] = s == c.tactique.defense ? monte(v, gainDef) : oublie(v);
  }
  for (final s in Style.values) {
    final v = c.autoAtt[s] ?? 30;
    c.autoAtt[s] = s == c.tactique.style ? monte(v, gainAtt) : oublie(v);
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

// ------------------------------------------------------------------ mutations professionnelles

// Chez les amateurs, le handball n'est pas le métier : un employeur peut muter un joueur
// loin du club, en pleine saison. Un emploi trouvé par le club protège un peu.
void mutationsProfessionnelles(Monde m, Random r) {
  final niv = m.niveauClub(m.moi);
  if (niv < 3 || m.semaine < 2) return;
  final c = m.monClub;
  final eff = c.effectif!;
  final base = niv >= 6 ? 0.0026 : 0.0010;
  for (final j in [...eff]) {
    if (j.age < 21 || j.age > 38) continue;
    if (r.nextDouble() >= base * (j.emploi ? 0.3 : 1)) continue;
    // Une destination lointaine.
    final loin = [
      for (final o in m.clubs)
        if (o.pays == 'FRA' && distanceKm(o.lat, o.lon, c.lat, c.lon) > 250) o
    ];
    if (loin.isEmpty) return;
    final dest = loin[r.nextInt(loin.length)];
    eff.remove(j);
    c.titulaires.remove(j.id);
    if (c.capitaine == j.id) c.capitaine = null;
    c.tireurs7.removeWhere((x) => x.$1 == j.id);
    c.gardiens7.removeWhere((x) => x.$1 == j.id);
    if (dest.effectif != null) dest.effectif!.add(j..reserve = false);
    m.message('Mutation professionnelle : ${j.complet}',
        'L\'employeur de ${j.complet} le mute à ${distanceKm(dest.lat, dest.lon, c.lat, c.lon).round()} km, '
        '${dest.ville != null ? 'à ${dest.ville}' : dest.comite >= 0 && dest.comite < m.nomsComites.length ? 'dans le département ${m.nomsComites[dest.comite]}' : 'en ${m.nomsLigues[dest.ligue]}'}. '
        'Il quitte le club en cours de saison${dest.effectif != null ? ' et signe à ${dest.nom}' : ''}.');
    return; // au plus une par semaine
  }
}
