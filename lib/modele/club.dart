// Les clubs : staff, installations, sponsors (et leurs emplois), finances, tactique, entraînement.
import 'dart:math';
import 'joueur.dart';

// ------------------------------------------------------------------ niveaux

// Note moyenne des joueurs selon le niveau de la division (1 = élite pro).
double noteDuNiveau(int niveau) => const {
      1: 15.6, 2: 14.2, 3: 13.0, 4: 12.0, 5: 11.2, 6: 10.4, 7: 9.8, 8: 9.2, 9: 8.6,
      10: 8.0, 11: 7.5, 12: 7.0, 13: 6.6,
    }[niveau.clamp(1, 13)]!;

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
    return [Role.adjoint, Role.kine, Role.gardiens, Role.preparateur, Role.medecin, Role.recruteur];
  }
  return Role.values;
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
  Inst.recrutement: 'Permet d\'embaucher des recruteurs et d\'observer plus loin.',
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

class Tactique {
  Systeme defense;
  Style style;
  Rythme rythme;
  SeptSix septSix;
  bool individuelle; // défense individuelle sur le meilleur attaquant adverse
  Tactique([this.defense = Systeme.d60, this.style = Style.equilibre, this.rythme = Rythme.normal,
      this.septSix = SeptSix.jamais, this.individuelle = false]);
  Tactique copie() => Tactique(defense, style, rythme, septSix, individuelle);
  List<int> versJson() => [defense.index, style.index, rythme.index, septSix.index, individuelle ? 1 : 0];
  static Tactique depuisJson(List j) => Tactique(Systeme.values[j[0]], Style.values[j[1]],
      Rythme.values[j[2]], SeptSix.values[j.length > 3 ? j[3] : 0], j.length > 4 && j[4] == 1);
}

enum Seance { equilibre, physique, technique, tir, defense, gardiens, tactique, recuperation }

const nomTheme = <Seance, String>{
  Seance.equilibre: 'Équilibré',
  Seance.physique: 'Physique',
  Seance.technique: 'Technique et passes',
  Seance.tir: 'Tir',
  Seance.defense: 'Défense',
  Seance.gardiens: 'Gardiens',
  Seance.tactique: 'Tactique et mental',
  Seance.recuperation: 'Récupération',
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
};

enum Intensite { legere, normale, forte }

const nomIntensite = {
  Intensite.legere: 'Légère',
  Intensite.normale: 'Normale',
  Intensite.forte: 'Forte',
};
