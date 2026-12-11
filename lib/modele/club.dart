// Les clubs : staff, installations, sponsors (et leurs emplois), finances, tactique, entraînement.
import 'dart:math';
import 'joueur.dart';

// ------------------------------------------------------------------ niveaux

// Note moyenne des joueurs selon le niveau de la division (1 = élite pro).
double noteDuNiveau(int niveau) => const {
      1: 17.0, 2: 14.6, 3: 13.0, 4: 12.0, 5: 11.2, 6: 10.4, 7: 9.8, 8: 9.2, 9: 8.6,
      10: 8.0, 11: 7.5, 12: 7.0, 13: 6.6,
    }[niveau.clamp(1, 13)]!;

// Le niveau de division où un joueur de cette note serait à sa place.
int niveauDeNote(double note) {
  for (var n = 1; n < 13; n++) {
    if (note >= noteDuNiveau(n) + 0.3) return n;
  }
  return 13;
}

bool estPro(int niveau) => niveau <= 2;

// Joueurs salariés à plein temps : seulement chez les pros (et quelques-uns en N1).
bool pleinTemps(int niveau) => niveau <= 2;

// Système de points : FFHB (amateurs) 3-2-1, LNH (pros) 2-1-0.
(int, int, int) points(int niveau) => estPro(niveau) ? (2, 1, 0) : (3, 2, 1);

// Budget annuel typique (euros) d'un club selon son niveau.
int budgetTypique(int niveau) => const {
      1: 6000000, 2: 2500000, 3: 900000, 4: 400000, 5: 180000, 6: 90000, 7: 55000,
      8: 38000, 9: 26000, 10: 18000, 11: 13000, 12: 10000, 13: 8000,
    }[niveau.clamp(1, 13)]!;

// Taille de la feuille de match.
int tailleFeuille(int niveau) => niveau <= 5 ? 16 : 14;

// ------------------------------------------------------------------ staff

enum Role { adjoint, gardiens, preparateur, kine, medecin, recruteur, formation }

const nomRole = {
  Role.adjoint: 'Entraîneur adjoint',
  Role.gardiens: 'Entraîneur des gardiens',
  Role.preparateur: 'Préparateur physique',
  Role.kine: 'Kinésithérapeute',
  Role.medecin: 'Médecin',
  Role.recruteur: 'Recruteur',
  Role.formation: 'Responsable du centre de formation',
};

const aideRole = {
  Role.adjoint: 'Améliore l\'entraînement de tous et la préparation des matchs.',
  Role.gardiens: 'Fait progresser les gardiens.',
  Role.preparateur: 'Progrès physiques, meilleure récupération, moins de blessures.',
  Role.kine: 'Raccourcit les blessures et aide à récupérer entre les matchs.',
  Role.medecin: 'Limite la gravité des blessures et évite les rechutes.',
  Role.recruteur: 'Révèle les vraies qualités des joueurs des autres clubs.',
  Role.formation: 'Améliore la qualité des jeunes du centre de formation.',
};

// Postes de staff qu'un club peut ouvrir selon son niveau (et donc son budget).
List<Role> rolesPossibles(int niveau) {
  if (niveau >= 11) return [];
  if (niveau >= 9) return [Role.adjoint];
  if (niveau >= 7) return [Role.adjoint, Role.kine];
  if (niveau == 6) return [Role.adjoint, Role.kine, Role.gardiens];
  if (niveau == 5) return [Role.adjoint, Role.kine, Role.gardiens, Role.preparateur];
  if (niveau == 4) {
    return [Role.adjoint, Role.kine, Role.gardiens, Role.preparateur, Role.medecin];
  }
  return [for (final r in Role.values) if (r != Role.recruteur) r]; // les recruteurs : voir cellule.dart
}

// Salaire mensuel d'un membre du staff selon sa compétence et le niveau.
int salaireStaff(int competence, int niveau) {
  if (niveau >= 9) return 0; // bénévole
  final base = estPro(niveau) ? 3500 : niveau <= 4 ? 1400 : niveau <= 6 ? 400 : 120;
  return (base * (0.5 + competence / 14)).round() ~/ 10 * 10;
}

class Membre {
  final int id;
  final String prenom, nom;
  final Role role;
  int competence; // 1 à 20
  int age;
  int salaire;
  int finContrat;
  final bool ancienJoueur;
  Membre(this.id, this.prenom, this.nom, this.role, this.competence, this.age, this.salaire,
      this.finContrat, {this.ancienJoueur = false});
  String get complet => '$prenom $nom';
  Map<String, dynamic> versJson() => {
        'id': id, 'p': prenom, 'n': nom, 'r': role.index, 'c': competence, 'a': age,
        's': salaire, 'f': finContrat, 'aj': ancienJoueur,
      };
  static Membre depuisJson(Map<String, dynamic> j) => Membre(j['id'], j['p'], j['n'],
      Role.values[j['r']], j['c'], j['a'], j['s'], j['f'], ancienJoueur: j['aj'] ?? false);
}

// ------------------------------------------------------------------ installations

enum Inst { salle, parking, musculation, infirmerie, formation, buvette, recrutement }

const nomInst = {
  Inst.salle: 'Salle',
  Inst.parking: 'Parking',
  Inst.musculation: 'Salle de musculation',
  Inst.infirmerie: 'Infirmerie et balnéo',
  Inst.formation: 'Centre de formation',
  Inst.buvette: 'Buvette et espace partenaires',
  Inst.recrutement: 'Cellule de recrutement',
};

const aideInst = {
  Inst.salle: 'Plus de places : plus de recettes les soirs de match.',
  Inst.parking: 'Les spectateurs viennent plus facilement.',
  Inst.musculation: 'Progrès physiques plus rapides.',
  Inst.infirmerie: 'Récupération plus rapide et blessures plus courtes.',
  Inst.formation: 'Des jeunes plus nombreux et plus doués chaque saison.',
  Inst.buvette: 'Recettes de buvette et sponsors plus généreux.',
  Inst.recrutement: 'Tes recruteurs observent davantage de joueurs chaque semaine.',
};

const capaciteSalle = [150, 400, 1000, 2500, 5000, 9000];

// Niveau de division minimal (le plus bas) pour construire chaque palier.
int niveauRequis(Inst i, int palier) => switch (i) {
      Inst.salle => const [13, 13, 9, 6, 4, 2][palier.clamp(0, 5)],
      Inst.formation => const [13, 8, 5, 3, 2, 1][palier.clamp(0, 5)],
      Inst.recrutement => const [13, 6, 4, 3, 2, 1][palier.clamp(0, 5)],
      _ => const [13, 11, 8, 6, 4, 2][palier.clamp(0, 5)],
    };

int coutInst(Inst i, int palier) {
  final base = switch (i) {
    Inst.salle => 40000,
    Inst.formation => 30000,
    Inst.parking => 8000,
    Inst.buvette => 5000,
    _ => 12000,
  };
  return (base * pow(2.6, palier - 1)).round() ~/ 1000 * 1000;
}

// ------------------------------------------------------------------ sponsors

class Sponsor {
  final String nom;
  int montant; // euros par saison
  int finSaison;
  int emplois; // emplois que ce partenaire peut proposer à des joueurs
  Sponsor(this.nom, this.montant, this.finSaison, this.emplois);
  List versJson() => [nom, montant, finSaison, emplois];
  static Sponsor depuisJson(List j) => Sponsor(j[0], j[1], j[2], j[3]);
}

const nomMairie = 'Mairie (soutien et emploi municipal)';
Sponsor emploiMairie(int saison) => Sponsor(nomMairie, 0, saison + 10, 1);

const _metiers = [
  'Boulangerie', 'Garage', 'Pharmacie', 'Assurances', 'Transports', 'BTP', 'Menuiserie',
  'Supermarché', 'Imprimerie', 'Agence immobilière', 'Plomberie', 'Électricité', 'Pizzeria',
  'Banque populaire régionale', 'Brasserie', 'Optique', 'Cabinet comptable', 'Concession auto',
  'Laiterie', 'Coopérative agricole', 'Hôtel', 'Salle de sport', 'Paysagiste', 'Informatique',
];

Sponsor creerSponsor(Random r, String ville, int niveau, int saison) {
  final montant = (budgetTypique(niveau) * (0.04 + r.nextDouble() * 0.12)).round() ~/ 100 * 100;
  final nom = '${_metiers[r.nextInt(_metiers.length)]} ${noms[r.nextInt(noms.length)]}';
  final emplois = niveau <= 8 ? r.nextInt(3) : r.nextInt(2);
  return Sponsor(nom, max(200, montant), saison + 1 + r.nextInt(3), emplois);
}

// ------------------------------------------------------------------ tactique et entraînement

enum Systeme { d60, d51, d321, d42 }

const nomSysteme = {
  Systeme.d60: '6-0 (tous sur la ligne)',
  Systeme.d51: '5-1 (un défenseur avancé)',
  Systeme.d321: '3-2-1 (défense étagée)',
  Systeme.d42: '4-2 (deux avancés)',
};

const aideSysteme = {
  Systeme.d60: 'Solide contre le pivot, mais laisse tirer de loin.',
  Systeme.d51: 'Équilibrée ; gêne un peu la circulation du ballon.',
  Systeme.d321: 'Agressive : vole des ballons et gêne les tirs de loin, mais ouvre le pivot et les ailes.',
  Systeme.d42: 'Coupe deux arrières adverses ; très exigeante physiquement, risquée au pivot.',
};

// Les six places de la défense, de gauche à droite (vues par les défenseurs). Leur nom change avec le système.
enum PlaceDef { extG, deuxG, centreG, centreD, deuxD, extD }

// La place où chaque attaquant défend d'habitude (ou celui qui le remplace en défense).
const placeNaturelle = {
  Poste.aig: PlaceDef.extG, Poste.arg: PlaceDef.deuxG, Poste.dc: PlaceDef.centreG,
  Poste.piv: PlaceDef.centreD, Poste.ard: PlaceDef.deuxD, Poste.aid: PlaceDef.extD,
};

// Ce que surveille chaque place : 'aile', 'loin' (tirs des arrières) ou 'pivot'.
const zonePlace = {
  PlaceDef.extG: 'aile', PlaceDef.deuxG: 'loin', PlaceDef.centreG: 'pivot',
  PlaceDef.centreD: 'pivot', PlaceDef.deuxD: 'loin', PlaceDef.extD: 'aile',
};

String nomPlace(PlaceDef p, Systeme s) => switch ((s, p)) {
      (Systeme.d321, PlaceDef.extG) => 'Avancé gauche',
      (Systeme.d321, PlaceDef.extD) => 'Avancé droit',
      (Systeme.d321, PlaceDef.centreG) => 'Pointe (avancé central)',
      (Systeme.d51, PlaceDef.centreG) => 'Avancé (le « 0 »)',
      (Systeme.d42, PlaceDef.deuxG) => 'Avancé gauche',
      (Systeme.d42, PlaceDef.deuxD) => 'Avancé droit',
      (_, PlaceDef.extG) => 'Extérieur gauche (1)',
      (_, PlaceDef.extD) => 'Extérieur droit (1)',
      (_, PlaceDef.deuxG) => 'Demi gauche (2)',
      (_, PlaceDef.deuxD) => 'Demi droit (2)',
      (_, PlaceDef.centreG) => 'Central gauche (3)',
      (_, PlaceDef.centreD) => 'Central droit (3)',
    };

// Les places avancées de chaque système (les autres sont sur la ligne des 6 m).
bool estAvance(PlaceDef p, Systeme s) => switch (s) {
      Systeme.d60 => false,
      Systeme.d51 => p == PlaceDef.centreG,
      Systeme.d321 => p == PlaceDef.extG || p == PlaceDef.extD || p == PlaceDef.centreG,
      Systeme.d42 => p == PlaceDef.deuxG || p == PlaceDef.deuxD,
    };

// Ce que demande chaque place de la défense (qualités et leur poids).
Map<Attr, double> qualitesPlace(PlaceDef p, Systeme s) => estAvance(p, s)
    ? const {Attr.interception: 3, Attr.vitesse: 2, Attr.def1c1: 2, Attr.endurance: 1, Attr.combativite: 1}
    : switch (p) {
        PlaceDef.extG || PlaceDef.extD => const {Attr.vitesse: 3, Attr.interception: 2, Attr.def1c1: 2, Attr.placement: 1},
        PlaceDef.deuxG || PlaceDef.deuxD => const {Attr.def1c1: 3, Attr.contre: 2, Attr.force: 2, Attr.placement: 1},
        _ => const {Attr.force: 3, Attr.contre: 3, Attr.placement: 2, Attr.detente: 1},
      };

// Ce que vaut un joueur à une place de la défense (même échelle que ses qualités, sur 20).
// Les centraux profitent de leur taille, les avancés souffrent d'un joueur lourd.
double valeurDefense(Joueur j, PlaceDef p, Systeme s) {
  var t = 0.0, n = 0.0;
  qualitesPlace(p, s).forEach((a, w) {
    t += j.v(a) * w;
    n += w;
  });
  var v = t / n;
  final avance = estAvance(p, s);
  if (!avance && (p == PlaceDef.centreG || p == PlaceDef.centreD)) v += ((j.taille - 188) / 6).clamp(-1.5, 1.5);
  if (avance) v -= ((j.poids - 95) / 10).clamp(0, 1.5);
  return v;
}

enum Style { equilibre, loin, pivot, ailes }

const nomStyle = {
  Style.equilibre: 'Équilibré',
  Style.loin: 'Tirs de loin',
  Style.pivot: 'Jeu au pivot',
  Style.ailes: 'Jeu par les ailes',
};

enum Rythme { lent, normal, rapide }

const nomRythme = {
  Rythme.lent: 'Lent (attaques longues, peu de pertes)',
  Rythme.normal: 'Normal',
  Rythme.rapide: 'Rapide (contre-attaques, plus de pertes)',
};

enum SeptSix { jamais, inferiorite, mene, toujours }

const nomSeptSix = {
  SeptSix.jamais: 'Jamais',
  SeptSix.inferiorite: 'Quand on est en infériorité numérique',
  SeptSix.mene: 'Quand on est mené en fin de match',
  SeptSix.toujours: 'Toujours (très risqué)',
};

// Combinaisons d'attaque (sauvegarde par numéro : n'ajouter qu'à la fin).
enum Combinaison {
  libre, croiseOppose, croisePivot, ecran, rentreeAig, rentreeAid, rentreeDemi, decalage, duel, kempa,
  espagnole, yago, // version 23 (sauvegardées par numéro : n'ajouter qu'à la fin)
}

// La kempa n'est plus proposée (gardée seulement pour relire les anciennes sauvegardes).
final List<Combinaison> combinaisonsJouables = [for (final c in Combinaison.values) if (c != Combinaison.kempa) c];

const infoCombinaison = <Combinaison, (String, String)>{
  Combinaison.libre: ('Jeu libre', 'Circulation du ballon, sans enclenchement.'),
  Combinaison.croiseOppose: ('Croisé à l\'opposé du pivot', 'Le demi-centre croise avec l\'arrière du côté sans pivot, qui tire lancé. Bon contre une 6-0.'),
  Combinaison.croisePivot: ('Croisé côté pivot', 'Même croisé du côté du pivot : il libère le pivot, qui reçoit et tire. Bon contre les défenses étagées.'),
  Combinaison.ecran: ('Écran du pivot', 'Le pivot bloque un défenseur pour libérer le tir de l\'arrière. Bon contre une 6-0.'),
  Combinaison.rentreeAig: ('Rentrée de l\'ailier gauche', 'Il vient en deuxième pivot. Bon contre une 5-1 ou une 3-2-1.'),
  Combinaison.rentreeAid: ('Rentrée de l\'ailier droit', 'Il vient en deuxième pivot. Bon contre une 5-1 ou une 3-2-1.'),
  Combinaison.rentreeDemi: ('Rentrée du demi-centre', 'Il passe et plonge en deuxième pivot. Bon contre une 5-1 ou une 3-2-1.'),
  Combinaison.decalage: ('Décalage jusqu\'à l\'aile', 'On fixe de proche en proche jusqu\'à l\'ailier. Idéal en supériorité numérique.'),
  Combinaison.duel: ('Duel de l\'arrière', 'On écarte le jeu pour le meilleur dribbleur. Bon contre une 4-2 ou une 3-2-1.'),
  Combinaison.kempa: ('Kempa', 'Passe lobée à un ailier en suspension dans la zone. Spectaculaire et risqué.'),
  Combinaison.espagnole: ('L\'espagnole', 'Croisé du demi-centre avec un ailier : l\'ailier coupe dans l\'intervalle ouvert et tire de près. Bon contre une 6-0 ou une 5-1.'),
  Combinaison.yago: ('Le yago', 'Croisé du demi-centre avec le pivot : on isole le défenseur central et le demi-centre le déborde. Bon contre une 6-0.'),
};

// Exclusion de 2 minutes : le poste laissé vide en attendant (n'ajouter qu'à la fin).
enum PosteVide { staff, sonPoste, aig, arg, dc, ard, aid, piv }

const nomPosteVide = {
  PosteVide.staff: 'Le staff décide',
  PosteVide.sonPoste: 'Le poste du joueur exclu',
  PosteVide.aig: 'L\'ailier gauche',
  PosteVide.arg: 'L\'arrière gauche',
  PosteVide.dc: 'Le demi-centre',
  PosteVide.ard: 'L\'arrière droit',
  PosteVide.aid: 'L\'ailier droit',
  PosteVide.piv: 'Le pivot',
};

const posteDuVide = {
  PosteVide.aig: Poste.aig, PosteVide.arg: Poste.arg, PosteVide.dc: Poste.dc,
  PosteVide.ard: Poste.ard, PosteVide.aid: Poste.aid, PosteVide.piv: Poste.piv,
};

enum Defense5 { staff, d50, d41 }

const nomDefense5 = {
  Defense5.staff: 'Le staff décide',
  Defense5.d50: '5-0 (tous sur la ligne)',
  Defense5.d41: '4-1 (un joueur avancé)',
};

class Tactique {
  PosteVide posteVide = PosteVide.staff;
  Defense5 defense5 = Defense5.staff;
  bool pauseExclusion = false; // arrêter le match à chaque exclusion dans mon équipe
  Map<Combinaison, int> combinaisons = {}; // 0 jamais, 1 parfois, 3 souvent ; vide : le staff choisit
  Combinaison? enSuperiorite, enInferiorite; // null : comme d'habitude
  Systeme defense;
  Style style;
  Rythme rythme;
  SeptSix septSix;
  bool individuelle; // défense individuelle sur le meilleur attaquant adverse
  Tactique([this.defense = Systeme.d60, this.style = Style.equilibre, this.rythme = Rythme.normal,
      this.septSix = SeptSix.jamais, this.individuelle = false]);
  Tactique copie() => depuisJson(versJson());
  List versJson() => [
        defense.index, style.index, rythme.index, septSix.index, individuelle ? 1 : 0,
        posteVide.index, defense5.index, pauseExclusion ? 1 : 0, enSuperiorite?.index, enInferiorite?.index,
        [for (final e in combinaisons.entries) [e.key.index, e.value]],
      ];
  static Tactique depuisJson(List j) => Tactique(Systeme.values[j[0]], Style.values[j[1]],
      Rythme.values[j[2]], SeptSix.values[j.length > 3 ? j[3] : 0], j.length > 4 && j[4] == 1)
    ..lireSuite(j);
  void lireSuite(List j) {
    if (j.length < 11) return; // partie d'avant la version 22
    posteVide = PosteVide.values[j[5]];
    defense5 = Defense5.values[j[6]];
    pauseExclusion = j[7] == 1;
    enSuperiorite = j[8] == null || j[8] == Combinaison.kempa.index ? null : Combinaison.values[j[8]];
    enInferiorite = j[9] == null || j[9] == Combinaison.kempa.index ? null : Combinaison.values[j[9]];
    combinaisons = {for (final x in j[10]) if (x[0] != Combinaison.kempa.index) Combinaison.values[x[0]]: x[1] as int};
  }
}

// L'ordre compte (sauvegarde par numéro) : n'ajouter qu'à la fin.
enum Seance {
  equilibre, physique, technique, tir, defense, gardiens, tactique, recuperation,
  endurance, musculation, vitesse, duels, contreAttaque, septMetres, gestes,
  automatismesDef, automatismesAtt, video, cohesion, opposition,
}

const nomTheme = <Seance, String>{
  Seance.equilibre: 'Équilibré',
  Seance.physique: 'Physique',
  Seance.technique: 'Technique et passes',
  Seance.tir: 'Tir',
  Seance.defense: 'Défense',
  Seance.gardiens: 'Gardiens',
  Seance.tactique: 'Supériorité et infériorité numériques',
  Seance.recuperation: 'Récupération',
  Seance.endurance: 'Endurance (course, fractionné)',
  Seance.musculation: 'Musculation',
  Seance.vitesse: 'Vitesse et appuis',
  Seance.duels: 'Duels 1 contre 1',
  Seance.contreAttaque: 'Montée de balle et contre-attaque',
  Seance.septMetres: 'Jets de 7 m',
  Seance.gestes: 'Gestes techniques',
  Seance.automatismesDef: 'Mise en place défensive',
  Seance.automatismesAtt: 'Répétition des combinaisons',
  Seance.video: 'Vidéo : étude de l\'adversaire',
  Seance.cohesion: 'Sortie d\'équipe',
  Seance.opposition: 'Match d\'entraînement',
};

// Caractéristiques travaillées par chaque thème.
const attrsTheme = {
  Seance.equilibre: <Attr>[],
  Seance.physique: [Attr.vitesse, Attr.endurance, Attr.force, Attr.detente],
  Seance.technique: [Attr.passe, Attr.feinte, Attr.vision],
  Seance.tir: [Attr.precision, Attr.puissance, Attr.septMetres],
  Seance.defense: [Attr.def1c1, Attr.contre, Attr.interception, Attr.placement],
  Seance.gardiens: [Attr.reflexes, Attr.placementGb, Attr.unContreUnGb, Attr.relance],
  Seance.tactique: [Attr.vision, Attr.sangFroid, Attr.discipline, Attr.placement],
  Seance.recuperation: <Attr>[],
  Seance.endurance: [Attr.endurance, Attr.combativite],
  Seance.musculation: [Attr.force, Attr.puissance, Attr.detente],
  Seance.vitesse: [Attr.vitesse, Attr.detente, Attr.feinte],
  Seance.duels: [Attr.def1c1, Attr.feinte, Attr.combativite, Attr.unContreUnGb],
  Seance.contreAttaque: [Attr.vitesse, Attr.passe, Attr.interception, Attr.relance],
  Seance.septMetres: [Attr.septMetres, Attr.sangFroid, Attr.reflexes],
  Seance.gestes: [Attr.creativite, Attr.feinte, Attr.precision],
  Seance.automatismesDef: [Attr.placement, Attr.interception, Attr.contre],
  Seance.automatismesAtt: [Attr.passe, Attr.vision, Attr.creativite, Attr.jeuPivot],
  Seance.video: [Attr.vision, Attr.placement, Attr.placementGb],
  Seance.cohesion: <Attr>[],
  Seance.opposition: <Attr>[],
};

// L'effet particulier d'une séance, en plus des qualités travaillées.
const effetSeance = {
  Seance.equilibre: 'Tout progresse un peu.',
  Seance.recuperation: 'Peu de progrès, mais les joueurs récupèrent beaucoup mieux.',
  Seance.tactique: 'Jouer à 6 contre 5 et à 5 contre 6 : mieux armés pendant les exclusions, tant que la séance est au programme.',
  Seance.automatismesDef: 'Chacun connaît sa place et ses glissements : la défense encaisse moins, tant que la séance est au programme.',
  Seance.automatismesAtt: 'Les combinaisons de ton répertoire réussissent plus souvent, tant que la séance est au programme. Travaille aussi le jeu avec le pivot.',
  Seance.video: 'Mieux préparés pour les matchs tant que la séance est au programme.',
  Seance.cohesion: 'Cohésion et moral en hausse, presque aucun progrès.',
  Seance.opposition: 'Un peu de tout. Fatigue un peu plus.',
};

// Nombre de séances collectives par semaine.
int nbSeances(int niveau) => niveau <= 2 ? 6 : niveau <= 5 ? 4 : niveau <= 8 ? 3 : 2;

// Les thèmes d'un stage intensif.
const themesStage = <String, (String, List<Seance>)>{
  'Physique': ('Vitesse, endurance, force. Un peu plus de risques de blessure.',
      [Seance.endurance, Seance.musculation, Seance.vitesse, Seance.physique, Seance.duels, Seance.physique]),
  'Attaque': ('Tir, gestes et style d\'attaque choisi.',
      [Seance.automatismesAtt, Seance.tir, Seance.gestes, Seance.technique, Seance.automatismesAtt, Seance.contreAttaque]),
  'Défense': ('Duels, gardiens et système de défense choisi.',
      [Seance.automatismesDef, Seance.defense, Seance.duels, Seance.gardiens, Seance.automatismesDef, Seance.defense]),
  'Cohésion': ('Vie de groupe : cohésion et moral, moins de progrès.',
      [Seance.cohesion, Seance.opposition, Seance.tactique, Seance.cohesion, Seance.equilibre, Seance.opposition]),
};

int coutStage(int niveau) => (budgetTypique(niveau) * 0.025).round() ~/ 10 * 10;

const semainesTypes = <String, List<Seance>>{
  'Équilibrée': [Seance.equilibre, Seance.automatismesAtt, Seance.automatismesDef, Seance.physique, Seance.tir, Seance.opposition],
  'Physique': [Seance.endurance, Seance.musculation, Seance.vitesse, Seance.physique, Seance.duels, Seance.recuperation],
  'Attaque': [Seance.automatismesAtt, Seance.tir, Seance.gestes, Seance.contreAttaque, Seance.technique, Seance.septMetres],
  'Défense': [Seance.automatismesDef, Seance.defense, Seance.duels, Seance.gardiens, Seance.contreAttaque, Seance.video],
  'Gros match': [Seance.video, Seance.recuperation, Seance.automatismesDef, Seance.automatismesAtt, Seance.septMetres, Seance.cohesion],
  'Esprit d\'équipe': [Seance.cohesion, Seance.opposition, Seance.automatismesAtt, Seance.automatismesDef, Seance.recuperation, Seance.equilibre],
};

// Programmes individuels (sauvegarde par numéro : n'ajouter qu'à la fin).
enum Programme {
  explosivite, cardio, musculation, tirLoin, finition, meneur, defenseur, recuperateur, mental, leader,
  gardienReflexes, gardienRelance, doubleSeance, prevention, allege,
}

const infoProgramme = <Programme, (String, List<Attr>, String)>{
  Programme.explosivite: ('Explosivité', [Attr.vitesse, Attr.detente], ''),
  Programme.cardio: ('Cardio', [Attr.endurance, Attr.combativite], ''),
  Programme.musculation: ('Musculation', [Attr.force, Attr.puissance], ''),
  Programme.tirLoin: ('Tir de loin', [Attr.precision, Attr.puissance, Attr.detente], ''),
  Programme.finition: ('Finition près du but', [Attr.precision, Attr.creativite, Attr.sangFroid], ''),
  Programme.meneur: ('Meneur de jeu', [Attr.passe, Attr.vision, Attr.feinte], ''),
  Programme.defenseur: ('Défenseur', [Attr.def1c1, Attr.placement, Attr.contre], ''),
  Programme.recuperateur: ('Récupérateur de ballons', [Attr.interception, Attr.vitesse, Attr.placement], ''),
  Programme.mental: ('Préparation mentale', [Attr.sangFroid, Attr.discipline], ''),
  Programme.leader: ('Futur capitaine', [Attr.leadership, Attr.combativite, Attr.discipline], ''),
  Programme.gardienReflexes: ('Réflexes et face-à-face', [Attr.reflexes, Attr.unContreUnGb], ''),
  Programme.gardienRelance: ('Placement et relance', [Attr.placementGb, Attr.relance], ''),
  Programme.doubleSeance: ('Double séance', [], 'Tout progresse plus vite, mais plus de fatigue et de blessures.'),
  Programme.prevention: ('Prévention des blessures', [], 'Deux fois moins de blessures à l\'entraînement, progrès un peu ralentis.'),
  Programme.allege: ('Programme allégé', [], 'Il récupère mieux et progresse moins : pour les anciens ou les joueurs fatigués.'),
};

bool programmePossible(Programme p, Joueur j) =>
    j.poste == Poste.gb
        ? !const {Programme.tirLoin, Programme.finition, Programme.meneur, Programme.defenseur, Programme.recuperateur}.contains(p)
        : p != Programme.gardienReflexes && p != Programme.gardienRelance;

// Ce que conseille l'adjoint, selon l'âge, la forme et le poste.
Programme programmeConseille(Joueur j) {
  if (j.zoneFragile != null) return Programme.prevention;
  if (j.age >= 33 || j.forme < 55) return Programme.allege;
  if (j.age <= 20 && j.forme >= 80 && j.robustesse >= 10) return Programme.doubleSeance;
  return switch (j.poste) {
    Poste.gb => j.v(Attr.reflexes) <= j.v(Attr.placementGb) ? Programme.gardienReflexes : Programme.gardienRelance,
    Poste.arg || Poste.ard => Programme.tirLoin,
    Poste.dc => Programme.meneur,
    Poste.aig || Poste.aid => j.v(Attr.vitesse) < 10 ? Programme.explosivite : Programme.finition,
    Poste.piv => j.v(Attr.force) < 10 ? Programme.musculation : Programme.finition,
    Poste.def => Programme.defenseur,
  };
}

enum Intensite { legere, normale, forte }

const nomIntensite = {
  Intensite.legere: 'Légère',
  Intensite.normale: 'Normale',
  Intensite.forte: 'Forte',
};
