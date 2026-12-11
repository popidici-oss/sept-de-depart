// Les joueurs : caractéristiques détaillées, personnalité, forme, moral, blessures, contrat.
import 'dart:math';

// Niveau d'un joueur (note interne sur 20) en étoiles, de 0,5 à 15 par demi-étoiles : de 0 à 5 en
// bronze (départemental, régional), de 5 à 10 en argent (national), de 10 à 15 en or (élite).
// Même échelle partout.
double etoilesNiveau(num note) {
  final e = note < 10.5 ? (note - 4) / 1.3 : note < 14.5 ? 5 + (note - 10.5) / 0.8 : 10 + (note - 14.5) / 1.0;
  return (e * 2).round().clamp(1, 30) / 2;
}

// Compétence d'un membre du staff (sur 20) en étoiles.
double etoilesStaff(num competence) => (competence * 1.5).round().clamp(1, 30) / 2;

// 0 : bronze, 1 : argent, 2 : or.
int metalEtoiles(double e) => e <= 5 ? 0 : e <= 10 ? 1 : 2;
const nomMetal = ['bronze', 'argent', 'or'];
String texteEtoiles(double e) {
  final n = e - 5 * metalEtoiles(e);
  return '${n < 1 ? '' : n.floor()}${n % 1 >= 0.5 ? '½' : ''}★ ${nomMetal[metalEtoiles(e)]}';
}

// Vitesse de progrès d'une qualité, de -1 (baisse) à 3 (très rapide), selon les points gagnés par semaine.
int niveauProgres(double parSemaine) =>
    parSemaine < -0.01 ? -1 : parSemaine < 0.02 ? 0 : parSemaine < 0.05 ? 1 : parSemaine < 0.1 ? 2 : 3;

// ------------------------------------------------------------------ parler à un joueur

enum Discours { feliciter, recadrer }

// Comment un joueur réagit quand l'entraîneur lui parle seul à seul : de -1 (très mal) à 1 (très
// bien). [note] : sa note du match (0 s'il n'a pas joué).
(double, String) reactionDiscours(Joueur j, Discours d, double note) {
  final bon = note >= 6.8, mauvais = note > 0 && note < 5.8;
  final p = j.perso;
  final n = j.court;
  if (d == Discours.feliciter) {
    if (bon) return p == Personnalite.mercenaire ? (0.5, '$n apprécie, mais préférerait une prime.') : (1, '$n est fier que tu aies remarqué son match.');
    if (mauvais) {
      return switch (p) {
        Personnalite.fragile => (0.5, '$n avait besoin d\'être rassuré : il relève la tête.'),
        Personnalite.talentueux => (-0.6, '$n se dit qu\'il peut continuer à se la couler douce.'),
        Personnalite.professionnel || Personnalite.competiteur => (-0.4, '$n sait qu\'il a été mauvais : tes compliments sonnent faux.'),
        _ => (-0.2, '$n ne comprend pas bien pourquoi tu le félicites.'),
      };
    }
    return p == Personnalite.fragile ? (0.8, '$n reprend confiance.') : (0.4, '$n te remercie.');
  }
  if (bon) {
    return p == Personnalite.teteBrulee ? (-1, '$n explose : il était bon et tu l\'engueules !') : (-0.8, '$n trouve ça injuste : il a été bon.');
  }
  final e = switch (p) {
    Personnalite.bosseur || Personnalite.professionnel || Personnalite.competiteur || Personnalite.leader => 0.9,
    Personnalite.talentueux => 0.7,
    Personnalite.discret || Personnalite.fidele => 0.4,
    Personnalite.mercenaire => 0.0,
    Personnalite.teteBrulee => -0.4,
    Personnalite.fragile => -0.9,
  };
  // Sans vrai reproche à lui faire, la remontrance passe moins bien.
  final x = mauvais ? e : e * 0.6 - 0.35;
  return (
    x,
    x > 0.5
        ? '$n encaisse et promet de réagir.'
        : x > 0.1
            ? '$n a compris le message.'
            : x > -0.1
                ? '$n hausse les épaules.'
                : p == Personnalite.fragile
                    ? '$n perd ses moyens, il est abattu.'
                    : p == Personnalite.teteBrulee
                        ? '$n s\'énerve et te répond.'
                        : '$n ne voit pas ce que tu lui reproches.'
  );
}

enum Poste { gb, aig, arg, dc, ard, aid, piv, def }

const abrPoste = {
  Poste.gb: 'GB', Poste.aig: 'AiG', Poste.arg: 'ArG', Poste.dc: 'DC',
  Poste.ard: 'ArD', Poste.aid: 'AiD', Poste.piv: 'Piv', Poste.def: 'Déf',
};

const nomPoste = {
  Poste.gb: 'Gardien', Poste.aig: 'Ailier gauche', Poste.arg: 'Arrière gauche',
  Poste.dc: 'Demi-centre', Poste.ard: 'Arrière droit', Poste.aid: 'Ailier droit',
  Poste.piv: 'Pivot',
  Poste.def: 'Défenseur',
};

const baseArriere = {Poste.arg, Poste.dc, Poste.ard};

const ordrePostes = [
  Poste.gb, Poste.aig, Poste.arg, Poste.dc, Poste.ard, Poste.aid, Poste.piv
];

// ------------------------------------------------------------------ caractéristiques

enum Attr {
  precision, puissance, passe, feinte, septMetres, // technique
  def1c1, contre, interception, placement, // défense
  vitesse, endurance, force, detente, // physique
  sangFroid, vision, combativite, leadership, discipline, // mental
  reflexes, placementGb, unContreUnGb, relance, // gardien
  creativite, // technique (ajoutée ensuite : rangée à la fin)
  jeuPivot, // technique : passes au pivot (arrières), écrans et déblocages (pivot) — version 23
}

const nomAttr = {
  Attr.precision: 'Précision de tir',
  Attr.puissance: 'Puissance de tir',
  Attr.passe: 'Passe',
  Attr.feinte: 'Feinte (1 contre 1)',
  Attr.septMetres: 'Jet de 7 m',
  Attr.def1c1: 'Défense 1 contre 1',
  Attr.contre: 'Contre',
  Attr.interception: 'Interception',
  Attr.placement: 'Placement défensif',
  Attr.vitesse: 'Vitesse',
  Attr.endurance: 'Endurance',
  Attr.force: 'Force',
  Attr.detente: 'Détente',
  Attr.sangFroid: 'Sang-froid',
  Attr.vision: 'Vision du jeu',
  Attr.combativite: 'Combativité',
  Attr.leadership: 'Leadership',
  Attr.discipline: 'Discipline',
  Attr.reflexes: 'Réflexes',
  Attr.placementGb: 'Placement (gardien)',
  Attr.unContreUnGb: 'Face-à-face',
  Attr.relance: 'Relance',
  Attr.creativite: 'Créativité',
  Attr.jeuPivot: 'Jeu avec le pivot',
};

enum Groupe { technique, defense, physique, mental, gardien }

const nomGroupe = {
  Groupe.technique: 'Technique',
  Groupe.defense: 'Défense',
  Groupe.physique: 'Physique',
  Groupe.mental: 'Mental',
  Groupe.gardien: 'Gardien',
};

Groupe groupeDe(Attr a) => a == Attr.creativite || a == Attr.jeuPivot
    ? Groupe.technique
    : a.index <= 4
    ? Groupe.technique
    : a.index <= 8
        ? Groupe.defense
        : a.index <= 12
            ? Groupe.physique
            : a.index <= 17
                ? Groupe.mental
                : Groupe.gardien;

const attrsGardien = [Attr.reflexes, Attr.placementGb, Attr.unContreUnGb, Attr.relance];

// Poids de chaque caractéristique dans la note d'un poste.
Map<Attr, double> poidsPoste(Poste p) => switch (p) {
      Poste.gb => {
          Attr.reflexes: 4, Attr.placementGb: 3, Attr.unContreUnGb: 2.5, Attr.relance: 1,
          Attr.sangFroid: 1.5, Attr.detente: 1, Attr.vitesse: 0.5,
        },
      Poste.aig || Poste.aid => {
          Attr.precision: 3, Attr.vitesse: 3, Attr.detente: 2, Attr.feinte: 1,
          Attr.def1c1: 1, Attr.interception: 1, Attr.sangFroid: 1, Attr.endurance: 1,
        },
      Poste.arg || Poste.ard => {
          Attr.puissance: 3, Attr.precision: 2.5, Attr.detente: 2, Attr.force: 1.5,
          Attr.def1c1: 1.5, Attr.contre: 1, Attr.passe: 1, Attr.feinte: 1, Attr.endurance: 1,
        },
      Poste.dc => {
          Attr.passe: 3, Attr.vision: 3, Attr.feinte: 2, Attr.precision: 1.5,
          Attr.puissance: 1, Attr.def1c1: 1, Attr.sangFroid: 1, Attr.endurance: 1,
        },
      Poste.piv => {
          Attr.force: 3, Attr.precision: 2, Attr.placement: 2, Attr.contre: 1.5,
          Attr.def1c1: 1.5, Attr.combativite: 1, Attr.sangFroid: 1, Attr.endurance: 1,
        },
      // Spécialiste défensif : il ne joue qu'en défense (il peut apprendre le pivot).
      Poste.def => {
          Attr.def1c1: 4, Attr.contre: 3, Attr.placement: 3, Attr.interception: 2, Attr.force: 2.5,
          Attr.combativite: 2, Attr.detente: 1, Attr.vitesse: 1, Attr.discipline: 1,
        },
    };

// Tous les postes, y compris le spécialiste défensif (les 7 postes du terrain : ordrePostes).
const tousPostes = [...ordrePostes, Poste.def];

enum Lateralite { droitier, gaucher, ambidextre }

const nomLateralite = {
  Lateralite.droitier: 'Droitier',
  Lateralite.gaucher: 'Gaucher',
  Lateralite.ambidextre: 'Ambidextre',
};

// Côté du terrain : un ailier gauche gaucher est très gêné (angle fermé), un arrière gauche
// gaucher un peu moins ; à droite c'est l'inverse. Sans effet au pivot, au centre, en défense, au but.
double effetLateralite(Lateralite l, Poste p) {
  if (l == Lateralite.ambidextre) return 1;
  final g = l == Lateralite.gaucher;
  return switch (p) {
    Poste.aig => g ? 0.8 : 1,
    Poste.arg => g ? 0.9 : 1,
    Poste.aid => g ? 1 : 0.86,
    Poste.ard => g ? 1 : 0.93,
    _ => 1,
  };
}

// Phase de jeu qu'un joueur aime peu (il s'y implique moins, à l'entraînement comme en match).
enum Desinteret { defense, physique, tactique, tir }

const nomDesinteret = {
  Desinteret.defense: 'la défense',
  Desinteret.physique: 'la préparation physique',
  Desinteret.tactique: 'la tactique',
  Desinteret.tir: 'le travail de tir',
};

// ------------------------------------------------------------------ personnalités

enum Personnalite {
  leader, bosseur, professionnel, competiteur, fidele,
  talentueux, fragile, teteBrulee, mercenaire, discret,
}

class InfoPerso {
  final String nom, description;
  final double progression; // multiplicateur des progrès à l'entraînement
  final double regularite; // 1 = régulier ; plus haut = performances en dents de scie
  final double pression; // effet dans les matchs serrés (+ = se sublime)
  final double discipline; // + = plus d'exclusions
  final double moralBanc; // sensibilité au manque de temps de jeu
  final double fidelite; // + = reste au club, accepte moins d'argent
  const InfoPerso(this.nom, this.description,
      {this.progression = 1, this.regularite = 1, this.pression = 0, this.discipline = 0,
      this.moralBanc = 1, this.fidelite = 0});
}

const infoPerso = {
  Personnalite.leader: InfoPerso('Leader',
      'Tire le groupe vers le haut : le moral de l\'équipe tient mieux, surtout s\'il est capitaine.',
      pression: 0.03, moralBanc: 1.3, fidelite: 0.1),
  Personnalite.bosseur: InfoPerso('Bosseur',
      'Ne lâche rien à l\'entraînement : progresse nettement plus vite.', progression: 1.35),
  Personnalite.professionnel: InfoPerso('Professionnel',
      'Sérieux et régulier ; prend soin de son corps (moins de blessures).',
      progression: 1.15, regularite: 0.7),
  Personnalite.competiteur: InfoPerso('Compétiteur',
      'Se sublime dans les matchs serrés et les grands rendez-vous.', pression: 0.06),
  Personnalite.fidele: InfoPerso('Fidèle',
      'Attaché au club : accepte un rôle de remplaçant et un salaire plus modeste.',
      moralBanc: 0.5, fidelite: 0.4),
  Personnalite.talentueux: InfoPerso('Talentueux mais nonchalant',
      'Très doué, mais travaille peu et alterne coups d\'éclat et matchs ratés.',
      progression: 0.75, regularite: 1.8),
  Personnalite.fragile: InfoPerso('Fragile mentalement',
      'Perd ses moyens sous la pression et quand les résultats sont mauvais.',
      pression: -0.07, regularite: 1.3),
  Personnalite.teteBrulee: InfoPerso('Tête brûlée',
      'Engagé, parfois trop : plus d\'exclusions, et râle s\'il ne joue pas.',
      discipline: 0.6, moralBanc: 1.6, pression: 0.02),
  Personnalite.mercenaire: InfoPerso('Mercenaire',
      'Va là où l\'argent est : demande plus et part facilement.', fidelite: -0.5),
  Personnalite.discret: InfoPerso('Discret', 'Pas de vague : un joueur sans histoire.'),
};

// ------------------------------------------------------------------ blessures

enum Gravite { legere, moyenne, grave }

class TypeBlessure {
  final String nom;
  final Gravite gravite;
  final int minSem, maxSem; // durée en semaines
  const TypeBlessure(this.nom, this.gravite, this.minSem, this.maxSem);
}

const typesBlessure = [
  TypeBlessure('Entorse de la cheville', Gravite.legere, 1, 3),
  TypeBlessure('Contracture musculaire', Gravite.legere, 1, 2),
  TypeBlessure('Doigt luxé', Gravite.legere, 1, 2),
  TypeBlessure('Coup au genou', Gravite.legere, 1, 2),
  TypeBlessure('Lumbago', Gravite.legere, 1, 3),
  TypeBlessure('Élongation à la cuisse', Gravite.moyenne, 3, 5),
  TypeBlessure('Entorse du genou', Gravite.moyenne, 3, 7),
  TypeBlessure('Déchirure musculaire', Gravite.moyenne, 4, 8),
  TypeBlessure('Tendinite de l\'épaule', Gravite.moyenne, 3, 6),
  TypeBlessure('Fracture de la main', Gravite.moyenne, 5, 8),
  TypeBlessure('Rupture des ligaments croisés', Gravite.grave, 26, 38),
  TypeBlessure('Luxation de l\'épaule', Gravite.grave, 10, 16),
  TypeBlessure('Rupture du tendon d\'Achille', Gravite.grave, 24, 36),
  TypeBlessure('Fracture du pied', Gravite.grave, 8, 14),
];

// Zone du corps touchée par chaque type de blessure (dans l'ordre de typesBlessure).
const zonesCorps = ['cheville', 'cuisse', 'main', 'genou', 'dos', 'épaule', 'pied'];
const zoneDeBlessure = [0, 1, 2, 3, 4, 1, 3, 1, 5, 2, 3, 5, 6, 6];

// Statistiques détaillées d'un joueur (un match ou toute une saison).
class StatsDetail {
  // Dans l'ordre de la sauvegarde : n'ajouter qu'à la fin.
  final List<int> v;
  StatsDetail([List<int>? l]) : v = List.filled(17, 0) {
    for (var i = 0; l != null && i < l.length && i < v.length; i++) {
      v[i] = l[i];
    }
  }
  int get matchs => v[0];
  int get minutes => v[1];
  int get buts => v[2];
  int get tirs => v[3];
  int get sept => v[4];
  int get septBut => v[5];
  int get passes => v[6]; // décisives
  int get pertes => v[7];
  int get interceptions => v[8];
  int get contres => v[9];
  int get arrets => v[10];
  int get subis => v[11];
  int get jaunes => v[12];
  int get deux => v[13];
  int get rouges => v[14];
  int get sept7Subis => v[15]; // gardien : jets de 7 m cadrés, et arrêtés
  int get sept7Arretes => v[16];

  void ajouter(StatsDetail d) {
    for (var i = 0; i < v.length; i++) {
      v[i] += d.v[i];
    }
  }

  // Évaluation moyenne par match : ce que le joueur apporte, moins ce qu'il coûte.
  double get evaluation => matchs == 0
      ? 0
      : (buts + passes + interceptions + contres + arrets - (subis - arrets) * 0.3 - (tirs - buts) - pertes - deux) / matchs;
}

class Blessure {
  final int type; // indice dans typesBlessure
  int semaines; // semaines restantes
  Blessure(this.type, this.semaines);
  TypeBlessure get info => typesBlessure[type];
  List<int> versJson() => [type, semaines];
}

// ------------------------------------------------------------------ joueur

class Joueur {
  final int id;
  String prenom, nom; // modifiables en mode édition
  Poste poste;
  int numero;
  int age;
  String nation = 'FRA'; // code du pays
  int naissance = 0; // AAAAMMJJ
  int taille = 185, poids = 85; // cm, kg
  final List<int> a; // caractéristiques, de 1 à 20, dans l'ordre de Attr
  int potentiel; // note maximale atteignable (caché)
  int apprentissage; // capacité d'apprentissage, 1 à 20 (cachée)
  int robustesse; // résistance aux blessures, 1 à 20 (cachée)
  Personnalite perso;
  int forme = 100; // fraîcheur physique
  int moral = 70;
  double derniereNote = 0; // note de son dernier match (0 : il n'a pas encore joué)
  int discussion = 0; // semaine de la dernière discussion avec l'entraîneur (saison × 100 + semaine)
  List<int>? repere; // ses qualités au début de la saison (joueurs de mon club)
  int gain(Attr x) => repere == null ? 0 : v(x) - repere![x.index];
  int saisonsCoach = 0; // saisons passées sous mes ordres
  double elan = 0; // effet de cette discussion sur le prochain match
  Blessure? blessure;
  int salaire; // euros par mois
  int finContrat; // dernière saison du contrat
  // Progrès fins accumulés à l'entraînement (un point entier = +1).
  final List<double> progresFins;
  // Statistiques de la saison et de la carrière.
  int matchs = 0, buts = 0, arrets = 0, exclusions = 0;
  double sommeNotes = 0;
  StatsDetail detail = StatsDetail(); // statistiques détaillées de la saison
  int carriereMatchs = 0, carriereButs = 0;
  bool veutStaff = false; // retraité intéressé par un poste dans un staff
  bool emploi = false; // le club lui a trouvé un emploi (via un partenaire)
  String? employeur; // le partenaire qui l'emploie (si emploi)
  bool aVendre = false; // placé sur la liste des transferts
  bool reserve = false; // joue avec l'équipe réserve
  String? parcours; // ex. « Ancien basketteur »
  Lateralite lateralite = Lateralite.droitier;
  final Map<Poste, int> postesAppris = {}; // poste -> habitude (0 à 100)
  Desinteret? desinteret;
  // Blessures passées par zone du corps : une zone souvent touchée devient fragile.
  final List<int> zonesBlessees = List.filled(zonesCorps.length, 0);

  // Risque de blessure accru par les blessures à répétition.
  double get fragilite => 1 + min(1.0, zonesBlessees.fold(0, (a, b) => a + b) * 0.12);
  // Zone la plus fragile (null si aucune).
  int? get zoneFragile {
    var best = -1, n = 1;
    for (var i = 0; i < zonesBlessees.length; i++) {
      if (zonesBlessees[i] > n) {
        n = zonesBlessees[i];
        best = i;
      }
    }
    return best < 0 ? null : best;
  }

  Joueur({
    required this.id,
    required this.prenom,
    required this.nom,
    required this.poste,
    required this.numero,
    required this.age,
    required this.a,
    required this.potentiel,
    required this.apprentissage,
    required this.robustesse,
    required this.perso,
    required this.salaire,
    required this.finContrat,
    List<double>? progresFins,
  }) : progresFins = progresFins ?? List.filled(Attr.values.length, 0.0);

  String get court => '${prenom[0]}. $nom';
  String get complet => '$prenom $nom';
  String get nomPays => nations[nation]?.$1 ?? nation;
  String get dateNaissance {
    if (naissance == 0) return '?';
    final s = '$naissance';
    return '${s.substring(6, 8)}/${s.substring(4, 6)}/${s.substring(0, 4)}';
  }
  int v(Attr x) => a[x.index];
  InfoPerso get infoP => infoPerso[perso]!;
  bool get disponible => blessure == null;
  double get noteMoyenne => matchs == 0 ? 0 : sommeNotes / matchs;

  // Note générale à son poste, de 1 à 20.
  double noteA(Poste p) {
    final w = poidsPoste(p);
    var s = 0.0, t = 0.0;
    w.forEach((k, x) {
      s += v(k) * x;
      t += x;
    });
    var n = s / t;
    // Un joueur de champ dans les buts (ou l'inverse) ne vaut pas grand-chose.
    if ((p == Poste.gb) != (poste == Poste.gb)) return n * 0.45;
    // Hors de son poste, il lui manque les automatismes (sauf s'il a appris ce poste).
    if (p != poste) n *= 0.78 + 0.22 * familiarite(p) / 100;
    return n * effetLateralite(lateralite, p);
  }

  // Habitude d'un poste (0 à 100). Le défenseur connaît déjà un peu le pivot.
  int familiarite(Poste p) {
    if (p == poste) return 100;
    final appris = postesAppris[p];
    if (appris != null) return max(appris, polyvalenceArriere(p) ?? 0);
    if (poste == Poste.def && p == Poste.piv) return 35;
    // Base arrière : un arrière passe à un autre poste de la base arrière sans travail. Selon le
    // joueur, au même niveau, ou avec une petite décote (toujours la même pour lui).
    final b = polyvalenceArriere(p);
    if (b != null) return b;
    if ((poste == Poste.aig && p == Poste.aid) || (poste == Poste.aid && p == Poste.aig)) return 40;
    return 10;
  }

  // Habitude naturelle d'un autre poste de la base arrière (null hors base arrière).
  int? polyvalenceArriere(Poste p) {
    if (!baseArriere.contains(poste) || !baseArriere.contains(p) || p == poste) return null;
    final h = ((id * 2654435761) ^ (p.index * 40503 + poste.index * 977)).abs() % 100;
    return h < 40 ? 100 : 66 + h % 30; // 4 fois sur 10 aussi bon ; sinon de 3 à 8 % de moins
  }

  // Sauvegarde ancienne (moins de qualités que maintenant) : donne une valeur au jeu avec le pivot.
  void reglerJeuPivot(int nbLues) {
    if (nbLues > Attr.jeuPivot.index) return;
    final base = poste == Poste.piv
        ? (v(Attr.force) + v(Attr.placement) + v(Attr.passe) + v(Attr.vision)) / 4 + 2
        : (v(Attr.passe) * 2 + v(Attr.vision)) / 3 + (bonusPoste(poste)[Attr.jeuPivot] ?? 0) - (poste == Poste.dc ? 2 : 0);
    a[Attr.jeuPivot.index] = (base + (id.abs() % 5) - 2).round().clamp(1, 20);
  }

  double get note => noteA(poste);
  int get noteEntiere => note.round();

  // État du jour : forme (fatigue) et moral jouent sur le rendement.
  double get condition => (0.72 + 0.28 * forme / 100) * (0.94 + 0.12 * moral / 100);

  // ------------------------------------------------ valeurs utilisées par le moteur de match
  double get tirLoin => v(Attr.precision) * 0.45 + v(Attr.puissance) * 0.35 + v(Attr.detente) * 0.2;
  double get tirAile => v(Attr.precision) * 0.6 + v(Attr.detente) * 0.25 + v(Attr.sangFroid) * 0.15;
  double get tirPivot => v(Attr.precision) * 0.5 + v(Attr.force) * 0.3 + v(Attr.sangFroid) * 0.2;
  double get tirContre => v(Attr.precision) * 0.5 + v(Attr.vitesse) * 0.3 + v(Attr.sangFroid) * 0.2;
  double get tir7m => v(Attr.septMetres) * 0.6 + v(Attr.sangFroid) * 0.4;
  double get jeuPasse => v(Attr.passe) * 0.6 + v(Attr.vision) * 0.4;
  double get defense =>
      v(Attr.def1c1) * 0.35 + v(Attr.placement) * 0.2 + v(Attr.force) * 0.15 +
      v(Attr.interception) * 0.15 + v(Attr.combativite) * 0.15;
  double get gardien =>
      v(Attr.reflexes) * 0.45 + v(Attr.placementGb) * 0.35 + v(Attr.unContreUnGb) * 0.2;
  double get gardienFace =>
      v(Attr.reflexes) * 0.35 + v(Attr.placementGb) * 0.2 + v(Attr.unContreUnGb) * 0.45;

  // Valeur marchande approximative (en euros), selon la note, l'âge et le niveau.
  int valeur(int niveauDivision) {
    final n = note;
    final ageF = age < 22 ? 1.3 : age < 28 ? 1.0 : age < 31 ? 0.7 : 0.35;
    final base = pow(n / 10, 4) * 4000;
    final niv = [0, 40.0, 15.0, 5.0, 2.5, 1.5, 1.0, 0.6, 0.4, 0.3, 0.2][niveauDivision.clamp(1, 10)];
    return (base * ageF * niv).round() ~/ 100 * 100;
  }

  void remiseAZeroSaison() {
    // Avec le temps, une ancienne blessure pèse un peu moins.
    for (var i = 0; i < zonesBlessees.length; i++) {
      if (zonesBlessees[i] > 0 && (i + age) % 2 == 0) zonesBlessees[i]--;
    }
    matchs = 0;
    buts = 0;
    arrets = 0;
    exclusions = 0;
    sommeNotes = 0;
    detail = StatsDetail();
    repere = null;
  }

  Map<String, dynamic> versJson() => {
        'id': id, 'p': prenom, 'n': nom, 'po': poste.index, 'num': numero, 'age': age,
        'nat': nation, 'nai': naissance, 'ta': taille, 'pd': poids,
        'a': a, 'pot': potentiel, 'app': apprentissage, 'rob': robustesse, 'pe': perso.index,
        'f': forme, 'm': moral, 'b': blessure?.versJson(), 'sal': salaire, 'fc': finContrat,
        'pf': [for (final x in progresFins) double.parse(x.toStringAsFixed(3))],
        'st': [matchs, buts, arrets, exclusions, sommeNotes, carriereMatchs, carriereButs],
        'vs': veutStaff, 'em': emploi, 'av': aVendre, 'res': reserve, 'pc': parcours,
        'lat': lateralite.index, 'pa': postesAppris.map((k, v) => MapEntry('${k.index}', v)), 'di': desinteret?.index,
        if (zonesBlessees.any((z) => z > 0)) 'zb': zonesBlessees,
        if (detail.matchs > 0) 'sd': detail.v,
        if (derniereNote > 0) 'dn': derniereNote,
        if (discussion > 0) 'dl': discussion,
        if (elan != 0) 'el': elan,
        if (saisonsCoach > 0) 'sc': saisonsCoach,
        if (emploi && employeur != null) 'emp': employeur,
        if (repere != null) 'rp': repere,
      };

  static Joueur depuisJson(Map<String, dynamic> j) {
    final x = Joueur(
      id: j['id'], prenom: j['p'], nom: j['n'], poste: Poste.values[j['po']], numero: j['num'],
      age: j['age'], a: [...List<int>.from(j['a']), for (var i = (j['a'] as List).length; i < Attr.values.length; i++) 9], potentiel: j['pot'], apprentissage: j['app'],
      robustesse: j['rob'], perso: Personnalite.values[j['pe']], salaire: j['sal'],
      finContrat: j['fc'],
      progresFins: [for (final v in j['pf']) (v as num).toDouble(), for (var i = (j['pf'] as List).length; i < Attr.values.length; i++) 0.0],
    )
      // Partie d'avant la version 23 : le jeu avec le pivot se déduit de ses qualités (toujours la même valeur).
      ..reglerJeuPivot((j['a'] as List).length)
      ..forme = j['f']
      ..moral = j['m']
      ..derniereNote = ((j['dn'] ?? 0) as num).toDouble()
      ..discussion = j['dl'] ?? 0
      ..repere = j['rp'] == null || (j['rp'] as List).length != Attr.values.length ? null : List<int>.from(j['rp'])
      ..elan = ((j['el'] ?? 0) as num).toDouble()
      ..saisonsCoach = j['sc'] ?? 0
      ..nation = j['nat'] ?? 'FRA'
      ..naissance = j['nai'] ?? 0
      ..taille = j['ta'] ?? 185
      ..poids = j['pd'] ?? 85
      ..veutStaff = j['vs'] ?? false
      ..emploi = j['em'] ?? false
      ..employeur = j['emp']
      ..aVendre = j['av'] ?? false
      ..reserve = j['res'] ?? false
      ..parcours = j['pc']
      ..lateralite = Lateralite.values[j['lat'] ?? 0]
      ..desinteret = j['di'] == null ? null : Desinteret.values[j['di']];
    ((j['pa'] ?? {}) as Map).forEach((k, v) => x.postesAppris[Poste.values[int.parse(k)]] = v);
    if (j['zb'] != null) {
      final zb = List<int>.from(j['zb']);
      for (var i = 0; i < zb.length && i < x.zonesBlessees.length; i++) {
        x.zonesBlessees[i] = zb[i];
      }
    }
    if (j['b'] != null) x.blessure = Blessure(j['b'][0], j['b'][1]);
    final st = j['st'] as List;
    x.matchs = st[0];
    x.buts = st[1];
    x.arrets = st[2];
    x.exclusions = st[3];
    x.sommeNotes = (st[4] as num).toDouble();
    x.carriereMatchs = st[5];
    x.carriereButs = st[6];
    if (j['sd'] != null) x.detail = StatsDetail(List<int>.from(j['sd']));
    return x;
  }
}

// ------------------------------------------------------------------ création

const prenoms = [
  'Lucas', 'Hugo', 'Théo', 'Nathan', 'Louis', 'Enzo', 'Maxime', 'Thomas', 'Antoine', 'Julien',
  'Romain', 'Kévin', 'Yanis', 'Mathis', 'Samuel', 'Bastien', 'Adrien', 'Quentin', 'Florian',
  'Dylan', 'Rayan', 'Malik', 'Jules', 'Victor', 'Arthur', 'Baptiste', 'Clément', 'Valentin',
  'Noah', 'Gabriel', 'Mehdi', 'Simon', 'Axel', 'Léo', 'Tom', 'Sacha', 'Nolan', 'Ethan', 'Erwan',
  'Loïc', 'Damien', 'Cyril', 'Karim', 'Ibrahim', 'Oscar', 'Paul', 'Marius', 'Timothée', 'Alexis',
  'Benjamin', 'Corentin', 'Dorian', 'Élie', 'Fabien', 'Guillaume', 'Hadrien', 'Ilan', 'Jérémy',
  'Kylian', 'Lenny', 'Mathéo', 'Nicolas', 'Olivier', 'Pierre', 'Raphaël', 'Sébastien', 'Tristan',
  'Ugo', 'Vincent', 'William', 'Xavier', 'Yohan', 'Zacharie', 'Aymeric', 'Bilal', 'Cédric',
  'Diego', 'Evan', 'Félix', 'Gaël', 'Hamza', 'Isaac', 'Jordan', 'Killian', 'Lilian', 'Mattéo',
  'Nassim', 'Owen', 'Robin', 'Steven', 'Teddy', 'Wassim', 'Youssef', 'Anthony', 'Brice',
];

const noms = [
  'Martin', 'Bernard', 'Durand', 'Petit', 'Moreau', 'Laurent', 'Garnier', 'Faure', 'Rousseau',
  'Blanc', 'Guérin', 'Muller', 'Henry', 'Roussel', 'Nicolas', 'Perrin', 'Morin', 'Mathieu',
  'Clément', 'Gauthier', 'Dumont', 'Lopez', 'Fontaine', 'Chevalier', 'Robin', 'Masson',
  'Sanchez', 'Gérard', 'Nguyen', 'Boyer', 'Denis', 'Lemaire', 'Duval', 'Joly', 'Gautier', 'Roger',
  'Roche', 'Roy', 'Noël', 'Meyer', 'Lucas', 'Meunier', 'Jean', 'Perez', 'Marchand', 'Dufour',
  'Blanchard', 'Barbier', 'Brun', 'Dumas', 'Brunet', 'Schmitt', 'Leroux', 'Colin', 'Fernandez',
  'Pierre', 'Renard', 'Arnaud', 'Rolland', 'Caron', 'Aubert', 'Giraud', 'Leclerc', 'Vidal',
  'Bourgeois', 'Renaud', 'Lemoine', 'Picard', 'Gaillard', 'Philippe', 'Lacroix', 'Fabre',
  'Dupuis', 'Olivier', 'Rodriguez', 'Da Silva', 'Hubert', 'Louis', 'Charles', 'Guillot',
  'Rivière', 'Le Gall', 'Guillaume', 'Adam', 'Rey', 'Moulin', 'Gonzalez', 'Berger', 'Lecomte',
  'Ménard', 'Fleury', 'Deschamps', 'Carpentier', 'Julien', 'Benoît', 'Paris', 'Maillard',
  'Marchal', 'Aubry', 'Vasseur', 'Le Roux', 'Renault', 'Jacquet', 'Collet', 'Prévost', 'Poirier',
  'Charpentier', 'Royer', 'Huet', 'Baron', 'Dupont', 'Pons', 'Paul', 'Laine', 'Carré', 'Breton',
  'Rémy', 'Schneider', 'Perrot', 'Barré', 'Marty', 'Cousin', 'Tessier', 'Bailly', 'Hamel',
  'Lebrun', 'Bouvier', 'Klein', 'Lefort', 'Bertrand', 'Gilbert', 'Bonnet', 'Lambert', 'Leroy',
  'Girard', 'André', 'Mercier', 'Dupuy', 'Bertin', 'Lejeune', 'Germain', 'Besson', 'Collin',
  'Leblanc', 'Weber', 'Hoarau', 'Ferrand', 'Millet', 'Tanguy', 'Bouchet', 'Morel', 'Hervé',
  'Pichon', 'Raynaud', 'Delmas', 'Cordier', 'Langlois', 'Texier', 'Vallet', 'Bousquet',
  'Poulain', 'Guichard', 'Lefèvre', 'Masse', 'Chauvin', 'Bodin', 'Lebon', 'Pasquier', 'Gros',
  'Grondin', 'Navarro', 'Ollivier', 'Rossi', 'Martinez', 'Chartier', 'Léger', 'Thibault',
  'Boucher', 'Didier', 'Laporte', 'Joubert', 'Sauvage', 'Bègue', 'Devaux', 'Maury', 'Évrard',
  'Tissot', 'Camus', 'Bigot', 'Payet', 'Bouvet', 'Lacoste', 'Bourdon', 'Grenier', 'Hardy',
  'Diallo', 'Traoré', 'Mendy', 'Koné', 'Benali', 'Haddad', 'Costa', 'Ferreira', 'Kerjean',
  'Le Bihan', 'Quéré', 'Etcheverry', 'Arrieta', 'Bianchi', 'Santini', 'Vogel', 'Kieffer',
  'Wagner', 'Fischer', 'Hoffmann', 'Lambertin', 'Delattre', 'Vandamme', 'Lefebvre', 'Dubois',
  'Fournier', 'Girardin', 'Boulanger', 'Marechal', 'Dumoulin', 'Pelletier', 'Chauvet', 'Guyot',
  'Riou', 'Salaün', 'Morvan', 'Cadiou', 'Le Goff', 'Kervella', 'Pasquet', 'Bonnin', 'Ribeiro',
  'Pereira', 'Monteiro', 'Ait Ali', 'Belkacem', 'Cissé', 'Sylla', 'Camara', 'Baldé', 'Ndiaye',
];

// Bonus de chaque poste sur les caractéristiques (le reste vaut 0).
Map<Attr, int> bonusPoste(Poste p) => switch (p) {
      Poste.gb => {
          Attr.reflexes: 2, Attr.placementGb: 2, Attr.unContreUnGb: 2, Attr.relance: 1,
          Attr.precision: -6, Attr.puissance: -6, Attr.feinte: -6, Attr.def1c1: -5,
          Attr.contre: -5, Attr.interception: -4, Attr.septMetres: -6, Attr.passe: -3, Attr.jeuPivot: -6,
        },
      Poste.aig || Poste.aid => {
          Attr.vitesse: 4, Attr.precision: 2, Attr.detente: 2, Attr.force: -2, Attr.puissance: -1,
          Attr.contre: -2, Attr.creativite: 1,
        },
      Poste.arg || Poste.ard => {
          Attr.puissance: 4, Attr.detente: 2, Attr.force: 1, Attr.contre: 2, Attr.precision: 1, Attr.jeuPivot: 1,
        },
      Poste.dc => {Attr.passe: 4, Attr.vision: 4, Attr.feinte: 2, Attr.force: -1, Attr.creativite: 2, Attr.jeuPivot: 3},
      Poste.piv => {
          Attr.force: 4, Attr.placement: 2, Attr.contre: 2, Attr.vitesse: -2, Attr.passe: -1,
          Attr.puissance: -1, Attr.creativite: -1, Attr.jeuPivot: 4,
        },
      Poste.def => {
          Attr.def1c1: 4, Attr.contre: 3, Attr.placement: 3, Attr.force: 2, Attr.combativite: 2,
          Attr.precision: -4, Attr.puissance: -2, Attr.feinte: -4, Attr.septMetres: -4, Attr.passe: -2,
          Attr.creativite: -3, Attr.jeuPivot: -3,
        },
    };

int _prochainId = 1;
int get prochainIdJoueur => _prochainId;
set prochainIdJoueur(int v) => _prochainId = v;

// Crée un joueur dont la note tourne autour de « niveau » (1 à 20).
Joueur creerJoueur(Random r, Poste p, double niveau, int saison,
    {int? age, Set<String>? nomsPris, int? numero, int niveauDivision = 9, String pays = 'FRA', int? id}) {
  final ag = age ?? (18 + r.nextInt(17));
  final nat = tirerNation(r, niveauDivision, pays);
  // Gabarit typique du poste, puis écart propre au joueur.
  final (tMoy, pMoy) = gabarit[p]!;
  double gauss() => sqrt(-2 * log(max(1e-9, r.nextDouble()))) * cos(2 * pi * r.nextDouble());
  final zt = gauss().clamp(-2.5, 2.5), zp = (gauss() * 0.7 + zt * 0.5).clamp(-2.5, 2.5);
  final taille = (tMoy + zt * 5.5).round();
  final poids = (pMoy + zp * 7).round();
  final bonus = bonusPoste(p);
  final gb = p == Poste.gb;
  final a = <int>[];
  for (final x in Attr.values) {
    final estGb = attrsGardien.contains(x);
    // Le jeu avec le pivot (ajouté en version 23) a son propre hasard, tiré des autres qualités : les
    // joueurs recréés par leur graine (jeunes, réserves) restent exactement les mêmes qu'avant.
    final alea = x == Attr.jeuPivot
        ? Random(a.fold<int>(taille * 31 + poids * 7 + ag, (t, v) => (t * 33 + v) & 0x7fffffff)).nextDouble()
        : r.nextDouble();
    double base = niveau + (bonus[x] ?? 0) + (alea * 6 - 3);
    if (estGb && !gb) base = 1 + r.nextInt(4).toDouble();
    if (x == Attr.leadership && ag < 23) base -= 2;
    if (x == Attr.endurance && ag > 31) base -= (ag - 31) * 0.5;
    // Effet du gabarit : grand = détente, contre, puissance ; lourd = force mais moins vif.
    base += switch (x) {
      Attr.detente => zt * 0.9 - zp * 0.4,
      Attr.contre => zt * 1.0,
      Attr.puissance => zt * 0.4 + zp * 0.5,
      Attr.force => zp * 1.2,
      Attr.vitesse => -zp * 0.8 - zt * 0.2,
      Attr.endurance => -zp * 0.5,
      Attr.feinte => -zt * 0.4,
      Attr.placementGb => zt * 0.6,
      Attr.reflexes => -zt * 0.2,
      _ => 0.0,
    };
    a.add(base.round().clamp(1, 20));
  }
  final (lPrenoms, lNoms) = nat == 'FRA' ? (prenoms, noms) : (nations[nat]!.$2, nations[nat]!.$3);
  String n;
  var essais = 0;
  do {
    n = lNoms[r.nextInt(lNoms.length)];
  } while (nomsPris != null && !nomsPris.add(n) && ++essais < 30);
  final j = Joueur(
    id: id ?? _prochainId++,
    prenom: lPrenoms[r.nextInt(lPrenoms.length)],
    nom: n,
    poste: p,
    numero: numero ?? (gb ? 1 : 2 + r.nextInt(30)),
    age: ag,
    a: a,
    potentiel: 0,
    apprentissage: 4 + r.nextInt(15),
    robustesse: 4 + r.nextInt(15),
    perso: _tirerPerso(r),
    salaire: 0,
    finContrat: saison + 1 + r.nextInt(3),
  );
  // Potentiel : les jeunes ont de la marge, les anciens ont atteint leur plafond.
  final marge = ag <= 19
      ? 1 + pow(r.nextDouble(), 2.2) * 6
      : ag <= 22
          ? 0.5 + pow(r.nextDouble(), 2) * 3.5
          : ag <= 25
              ? r.nextDouble() * 2
              : 0.0;
  j.potentiel = (j.note + marge).round().clamp(j.noteEntiere, 20);
  j.nation = nat;
  j.taille = taille;
  j.poids = poids;
  // Latéralité : environ 15 % de gauchers, mais les postes de droite en attirent beaucoup.
  final pGaucher = switch (p) {
    Poste.aid => 0.7,
    Poste.ard => 0.6,
    Poste.aig || Poste.arg => 0.04,
    _ => 0.15,
  };
  final lx = r.nextDouble();
  j.lateralite = lx < 0.02 ? Lateralite.ambidextre : lx < 0.02 + pGaucher ? Lateralite.gaucher : Lateralite.droitier;
  // Un joueur sur quatre traîne un peu des pieds sur une phase de jeu.
  if (r.nextDouble() < 0.25) j.desinteret = Desinteret.values[r.nextInt(Desinteret.values.length)];
  j.naissance = (saison - ag) * 10000 + (1 + r.nextInt(12)) * 100 + 1 + r.nextInt(28);
  return j;
}

// Taille (cm) et poids (kg) moyens par poste.
const gabarit = {
  Poste.gb: (191, 93),
  Poste.aig: (181, 79),
  Poste.aid: (181, 79),
  Poste.arg: (194, 97),
  Poste.ard: (193, 95),
  Poste.dc: (187, 88),
  Poste.piv: (194, 108),
  Poste.def: (195, 102),
};

// Nationalités par championnat : une majorité de joueurs du pays, puis les nations qu'on
// retrouve réellement dans ces championnats (plus d'étrangers en haut de la pyramide).
const _etrangersDe = {
  'FRA': ['ESP', 'CRO', 'SRB', 'DEN', 'NOR', 'TUN', 'EGY', 'BRA', 'POR', 'MNE', 'SLO', 'ISL', 'ALG', 'SWE', 'MKD', 'HUN'],
  'GER': ['DEN', 'SWE', 'NOR', 'ISL', 'CRO', 'SLO', 'AUT', 'NED', 'SUI', 'POL', 'ESP', 'FRA', 'SRB', 'HUN'],
  'ESP': ['ARG', 'BRA', 'POR', 'CUB', 'URU', 'FRA', 'SRB', 'MNE', 'EGY', 'CRO'],
  'AUTRE': ['DEN', 'SWE', 'NOR', 'CRO', 'SRB', 'SLO', 'ESP', 'FRA', 'GER', 'HUN', 'POL', 'POR', 'MKD', 'ISL', 'BRA'],
};
// Chez les amateurs français : surtout des joueurs venus de pays voisins ou proches.
const _etrangersAmateurs = ['POR', 'ALG', 'TUN', 'MAR', 'ESP', 'BEL', 'ITA', 'SEN'];

String tirerNation(Random r, int niveauDivision, [String pays = 'FRA']) {
  if (pays != 'FRA') {
    final local = pays == 'GER'
        ? (niveauDivision <= 1 ? 0.6 : 0.75)
        : pays == 'ESP'
            ? (niveauDivision <= 1 ? 0.7 : 0.82)
            : 0.7;
    if (r.nextDouble() < local) return nations.containsKey(pays) ? pays : 'FRA';
    final l = (_etrangersDe[pays] ?? _etrangersDe['AUTRE']!).where((x) => x != pays).toList();
    return l[r.nextInt(l.length)];
  }
  final pEtranger = switch (niveauDivision) {
    1 => 0.38,
    2 => 0.25,
    3 => 0.12,
    4 => 0.08,
    5 => 0.05,
    _ => 0.025,
  };
  if (r.nextDouble() >= pEtranger) return 'FRA';
  final l = niveauDivision <= 5 ? _etrangersDe['FRA']! : _etrangersAmateurs;
  return l[r.nextInt(l.length)];
}

// Pays : nom, prénoms, noms (des noms courants, inventés pour le jeu).
const nations = <String, (String, List<String>, List<String>)>{
  'FRA': ('France', [], []),
  'ESP': ('Espagne', ['Álvaro', 'Jorge', 'Daniel', 'Adrià', 'Iker', 'Raúl', 'Sergio', 'Pablo', 'Javier', 'Carlos',
        'Unai', 'Aitor', 'Rubén', 'Víctor', 'Marc', 'Pol', 'Agustín', 'Ian', 'Gonzalo', 'Ángel'],
      ['García', 'Fernández', 'Martínez', 'López', 'Sánchez', 'Romero', 'Navarro', 'Ortega', 'González', 'Rodríguez',
        'Pérez', 'Gómez', 'Díaz', 'Moreno', 'Muñoz', 'Álvarez', 'Ruiz', 'Jiménez', 'Hernández', 'Torres', 'Domínguez',
        'Vázquez', 'Ramos', 'Gil', 'Serrano', 'Blanco', 'Molina', 'Castro', 'Ortiz', 'Rubio', 'Marín', 'Sanz', 'Iglesias',
        'Garrido', 'Cortés', 'Lozano', 'Guerrero', 'Cano', 'Prieto', 'Méndez', 'Calvo', 'Gallego', 'Vidal', 'León']),
  'DEN': ('Danemark', ['Mads', 'Magnus', 'Rasmus', 'Mikkel', 'Emil', 'Kasper', 'Jonas'],
      ['Jensen', 'Nielsen', 'Hansen', 'Pedersen', 'Andersen', 'Larsen', 'Sørensen']),
  'NOR': ('Norvège', ['Sander', 'Kristian', 'Harald', 'Eivind', 'Magnus', 'Tobias'],
      ['Johansen', 'Olsen', 'Berg', 'Haugen', 'Bakke', 'Lie', 'Dahl']),
  'SWE': ('Suède', ['Erik', 'Oscar', 'Felix', 'Lukas', 'Albin', 'Hampus'],
      ['Andersson', 'Karlsson', 'Nilsson', 'Lindberg', 'Eriksson', 'Holm']),
  'CRO': ('Croatie', ['Luka', 'Ivan', 'Marko', 'Domagoj', 'Igor', 'Josip'],
      ['Horvat', 'Kovačić', 'Babić', 'Marić', 'Jurić', 'Novak']),
  'SRB': ('Serbie', ['Nemanja', 'Stefan', 'Miloš', 'Dragan', 'Nikola'],
      ['Jovanović', 'Petrović', 'Nikolić', 'Marković', 'Đorđević']),
  'SLO': ('Slovénie', ['Blaž', 'Jure', 'Matej', 'Gašper', 'Žiga'],
      ['Novak', 'Kranjc', 'Zupan', 'Potočnik', 'Kovač']),
  'HUN': ('Hongrie', ['Bence', 'Máté', 'Dániel', 'Zoltán', 'Ádám'],
      ['Nagy', 'Kovács', 'Szabó', 'Tóth', 'Varga', 'Horváth']),
  'GER': ('Allemagne', ['Lukas', 'Jannik', 'Felix', 'Tim', 'Niklas', 'Paul', 'Jonas', 'Leon', 'Finn', 'Moritz',
        'Max', 'Julian', 'Philipp', 'Jan', 'Tobias', 'Fabian', 'Kai', 'Nils', 'Simon', 'Hendrik'],
      ['Schmidt', 'Weber', 'Wagner', 'Becker', 'Hoffmann', 'Schäfer', 'Müller', 'Schneider', 'Fischer', 'Meyer',
        'Koch', 'Bauer', 'Richter', 'Klein', 'Wolf', 'Schröder', 'Neumann', 'Schwarz', 'Zimmermann', 'Braun',
        'Krüger', 'Hofmann', 'Hartmann', 'Lange', 'Schmitt', 'Werner', 'Krause', 'Meier', 'Lehmann', 'Schulz',
        'Köhler', 'Herrmann', 'König', 'Walter', 'Mayer', 'Huber', 'Kaiser', 'Fuchs', 'Peters', 'Lang', 'Möller']),
  'ISL': ('Islande', ['Gísli', 'Ómar', 'Aron', 'Bjarki', 'Viggó'],
      ['Jónsson', 'Gunnarsson', 'Sigurðsson', 'Kristjánsson', 'Pálsson']),
  'POR': ('Portugal', ['João', 'Miguel', 'Rui', 'Tiago', 'Pedro'],
      ['Silva', 'Santos', 'Ferreira', 'Pereira', 'Costa', 'Martins']),
  'EGY': ('Égypte', ['Ahmed', 'Mohamed', 'Omar', 'Youssef', 'Karim'],
      ['Hassan', 'Mostafa', 'Ibrahim', 'Mahmoud', 'Fathy']),
  'TUN': ('Tunisie', ['Amine', 'Wael', 'Oussama', 'Skander', 'Mehdi'],
      ['Ben Ali', 'Trabelsi', 'Jaziri', 'Gharbi', 'Ayari']),
  'ALG': ('Algérie', ['Rafik', 'Messaoud', 'Hichem', 'Riad', 'Sofiane'],
      ['Benali', 'Bouzid', 'Haddad', 'Mansouri', 'Saidi']),
  'BRA': ('Brésil', ['Thiago', 'Rafael', 'Lucas', 'Gustavo', 'Bruno'],
      ['Souza', 'Oliveira', 'Lima', 'Rodrigues', 'Alves']),
  'POL': ('Pologne', ['Kamil', 'Piotr', 'Michał', 'Szymon', 'Jakub'],
      ['Nowak', 'Kowalski', 'Wiśniewski', 'Wójcik', 'Kamiński']),
  'BEL': ('Belgique', ['Arthur', 'Louis', 'Jules', 'Thibault', 'Senne'],
      ['Peeters', 'Janssens', 'Maes', 'Claes', 'Dubois']),
  'SUI': ('Suisse', ['Luca', 'Noah', 'Nicolas', 'Lenny', 'Andy'],
      ['Müller', 'Meier', 'Brunner', 'Gerber', 'Keller']),
  'MNE': ('Monténégro', ['Vuk', 'Milos', 'Branko', 'Stefan'],
      ['Vujović', 'Radović', 'Popović', 'Lazović']),
  'AUT': ('Autriche', ['Florian', 'Lukas', 'Sebastian', 'Tobias', 'Nikola'],
      ['Gruber', 'Huber', 'Bauer', 'Wagner', 'Pichler', 'Steiner', 'Moser']),
  'NED': ('Pays-Bas', ['Daan', 'Bram', 'Luuk', 'Kay', 'Rutger', 'Jasper'],
      ['de Jong', 'Jansen', 'de Vries', 'van Dijk', 'Bakker', 'Visser', 'Smit', 'Mulder']),
  'ARG': ('Argentine', ['Federico', 'Matías', 'Diego', 'Santiago', 'Lucas', 'Pablo'],
      ['Simonet', 'Vieyra', 'Pizarro', 'Moreno', 'Carou', 'Ferraro', 'Bertolini']),
  'CUB': ('Cuba', ['Yoel', 'Rafael', 'Ángel', 'Yunior', 'Osmany'],
      ['Hernández', 'Pérez', 'Cuesta', 'Duvergel', 'Carballo']),
  'URU': ('Uruguay', ['Facundo', 'Martín', 'Agustín', 'Joaquín'],
      ['Silva', 'Rodríguez', 'Pereira', 'Méndez']),
  'MAR': ('Maroc', ['Youssef', 'Amine', 'Hamza', 'Anas', 'Mehdi', 'Reda'],
      ['El Amrani', 'Benjelloun', 'Alaoui', 'Bennani', 'Tazi', 'Idrissi']),
  'ITA': ('Italie', ['Marco', 'Luca', 'Matteo', 'Andrea', 'Davide'],
      ['Rossi', 'Russo', 'Ferrari', 'Esposito', 'Bianchi', 'Romano']),
  'SEN': ('Sénégal', ['Moussa', 'Ousmane', 'Mamadou', 'Ibrahima'],
      ['Diop', 'Ndiaye', 'Sow', 'Fall', 'Diallo']),
  'MKD': ('Macédoine du Nord', ['Filip', 'Kiril', 'Goce', 'Stojanče'],
      ['Lazarov', 'Markovski', 'Stoilov', 'Ristovski', 'Kuzmanovski']),
  'ROU': ('Roumanie', ['Andrei', 'Ionuț', 'Alexandru', 'Mihai'],
      ['Popescu', 'Ionescu', 'Dumitru', 'Stan', 'Constantin']),
};

Personnalite _tirerPerso(Random r) {
  const poids = {
    Personnalite.discret: 26, Personnalite.bosseur: 12, Personnalite.professionnel: 12,
    Personnalite.leader: 7, Personnalite.competiteur: 10, Personnalite.fidele: 10,
    Personnalite.talentueux: 6, Personnalite.fragile: 7, Personnalite.teteBrulee: 6,
    Personnalite.mercenaire: 4,
  };
  var x = r.nextInt(100);
  for (final e in poids.entries) {
    x -= e.value;
    if (x < 0) return e.key;
  }
  return Personnalite.discret;
}
