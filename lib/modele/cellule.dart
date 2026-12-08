// La cellule de recrutement. On ne connaît que ce qu'on a vu : les adversaires de sa poule, les pros
// français, et ce que rapportent les recruteurs envoyés sur le terrain.
//  - petits clubs : un bénévole défrayé, près de chez soi, quelques semaines au plus ;
//  - dès la Nationale 3 : toute la France et les pays voisins ; dès la D2 : le monde entier ;
//  - après l'observation, le recruteur rédige son rapport lui-même ; dès la D2, un analyste
//    peut s'en charger (un rapport à la fois) et le recruteur repart aussitôt.
import 'dart:math';
import 'joueur.dart';
import 'club.dart';
import 'jeunes.dart';
import 'monde.dart';
import 'transferts.dart';

class Agent {
  final int id;
  final String nom;
  int age;
  final int oeil; // justesse de ses estimations
  final int jeunes; // flair pour les jeunes à potentiel
  final int reseau; // nombre de joueurs vus par semaine
  final int redaction; // vitesse d'écriture des rapports
  String? zone; // en mission (ou en train de rédiger)
  int restantes = 0, duree = 0; // semaines d'observation
  int rapport = 0; // semaines de rédaction restantes
  int donnees = 0;
  String? derniere; // dernière zone, pour renouveler
  Agent(this.id, this.nom, this.age, this.oeil, this.jeunes, this.reseau, this.redaction);
  bool get libre => zone == null;
  double get moyenne => (oeil + jeunes + reseau + redaction) / 4;
  List versJson() => [id, nom, age, oeil, jeunes, reseau, redaction, zone, restantes, duree, rapport, donnees, derniere];
  static Agent depuisJson(List j) => Agent(j[0], j[1], j[2], j[3], j[4], j[5], j[6])
    ..zone = j[7]
    ..restantes = j[8]
    ..duree = j[9]
    ..rapport = j[10]
    ..donnees = j[11]
    ..derniere = j[12];
}

// Un dossier chez l'analyste : zone, semaines observées, données, œil et flair du recruteur.
class Dossier {
  final String zone, recruteur;
  final int duree, donnees, oeil, jeunes;
  int reste; // semaines de travail restantes (0 : pas commencé)
  Dossier(this.zone, this.recruteur, this.duree, this.donnees, this.oeil, this.jeunes, [this.reste = 0]);
  List versJson() => [zone, recruteur, duree, donnees, oeil, jeunes, reste];
  static Dossier depuisJson(List j) => Dossier(j[0], j[1], j[2], j[3], j[4], j[5], j[6]);
}

class Cellule {
  final List<Agent> recruteurs = [];
  Agent? analyste;
  final List<Dossier> dossiers = [];
  final Map<int, int> connus = {}; // joueur -> imprécision (0 : parfaitement connu, 3 : très vague)
  Map<String, dynamic> versJson() => {
        'r': [for (final a in recruteurs) a.versJson()],
        'a': analyste?.versJson(),
        'd': [for (final d in dossiers) d.versJson()],
        'c': [for (final e in connus.entries) ...[e.key, e.value]],
      };
  void charger(Map j) {
    recruteurs.addAll([for (final a in j['r']) Agent.depuisJson(a)]);
    if (j['a'] != null) analyste = Agent.depuisJson(j['a']);
    dossiers.addAll([for (final d in j['d']) Dossier.depuisJson(d)]);
    final c = j['c'] as List;
    for (var i = 0; i + 1 < c.length; i += 2) {
      connus[c[i]] = c[i + 1];
    }
  }
}

int maxRecruteurs(int niv) => niv >= 6 ? 1 : const {5: 2, 4: 2, 3: 3, 2: 4}[niv] ?? 5;

// Durée maximale d'une observation, en semaines.
int dureeMax(int niv) => niv >= 11 ? 1 : niv >= 8 ? 2 : niv >= 6 ? 3 : 4;

// Frais d'une semaine sur le terrain : essence et sandwichs en bas, avion et hôtel en haut.
int fraisSemaine(int niv, String zone) {
  final base = const {1: 900, 2: 600, 3: 300, 4: 200, 5: 130, 6: 80, 7: 60, 8: 45, 9: 30, 10: 25}[niv] ?? 15;
  return zone[0] != 'P' ? base : voisins.contains(zone.substring(1)) ? base * 2 : base * 4;
}

const voisins = ['ESP', 'GER', 'ITA', 'BEL', 'SUI'];

// Zones possibles : C + comité, L + ligue, P + pays.
List<String> zonesPossibles(Monde m) {
  final niv = m.niveauClub(m.moi), c = m.monClub;
  final comites = {for (final x in m.clubs) if (x.pays == 'FRA' && x.comite >= 0 && (niv <= 5 || x.ligue == c.ligue)) x.comite};
  return [
    if (c.comite >= 0) 'C${c.comite}',
    if (niv <= 8) for (final k in comites) if (k != c.comite) 'C$k',
    if (niv <= 5) for (var l = 0; l < m.nomsLigues.length; l++) if (m.clubs.any((x) => x.pays == 'FRA' && x.ligue == l)) 'L$l',
    if (niv <= 5) for (final p in voisins) 'P$p',
    if (niv <= 2) for (final p in nations.keys) if (p != 'FRA' && !voisins.contains(p)) 'P$p',
    if (c.comite < 0 && niv > 5) 'L${c.ligue}',
  ];
}

String nomZoneRecrutement(Monde m, String z) {
  final k = z.substring(1);
  return z[0] == 'C' ? m.nomsComites[int.parse(k)] : z[0] == 'L' ? 'Ligue ${m.nomsLigues[int.parse(k)]}' : nations[k]?.$1 ?? k;
}

Agent _creerAgent(Random r, int id, int niv) {
  int q() => (noteDuNiveau(niv) + r.nextDouble() * 8 - 4).round().clamp(1, 20);
  return Agent(id, '${prenoms[r.nextInt(prenoms.length)]} ${noms[r.nextInt(noms.length)]}', 28 + r.nextInt(35), q(), q(), q(), q());
}

// Les candidats de la saison (les mêmes à chaque ouverture de l'écran).
List<Agent> candidatsCellule(Monde m, {bool analyste = false}) {
  final niv = m.niveauClub(m.moi);
  final pris = {...m.cellule.recruteurs.map((a) => a.id), m.cellule.analyste?.id};
  return [
    for (var k = 0; k < 8; k++)
      _creerAgent(Random(m.saison * 1009 + m.moi * 31 + k + (analyste ? 50 : 0)), m.saison * 100 + k + (analyste ? 50 : 0), niv)
  ].where((a) => !pris.contains(a.id)).toList();
}

// Bénévole jusqu'en Nationale 3 ; salarié au-dessus.
int salaireAgent(Agent a, int niv) => niv >= 5 ? 0 : (salaireStaff(a.moyenne.round(), niv) * 0.7).round() ~/ 10 * 10;
int salairesCellule(Monde m) {
  final niv = m.niveauClub(m.moi);
  return [...m.cellule.recruteurs, if (m.cellule.analyste != null) m.cellule.analyste!].fold(0, (s, a) => s + salaireAgent(a, niv));
}

// Après une descente : l'analyste et les recruteurs en trop s'en vont.
void ajusterCellule(Monde m) {
  final niv = m.niveauClub(m.moi), c = m.cellule, partis = <String>[];
  if (niv > 2 && c.analyste != null) {
    partis.add(c.analyste!.nom);
    c.analyste = null;
  }
  while (c.recruteurs.length > maxRecruteurs(niv)) {
    partis.add(c.recruteurs.removeLast().nom);
  }
  if (partis.isNotEmpty) m.message('Cellule de recrutement réduite', 'À ce niveau, le club ne peut plus garder : ${partis.join(', ')}.');
}

// Tout club a au moins une personne de bonne volonté.
void amorcerCellule(Monde m) {
  if (m.cellule.recruteurs.isEmpty) m.cellule.recruteurs.add(candidatsCellule(m).first);
}

String? partirEnMission(Monde m, Agent a, String zone, int semaines) {
  final cout = fraisSemaine(m.niveauClub(m.moi), zone) * semaines;
  if (!a.libre) return '${a.nom} est déjà occupé.';
  if (m.monClub.solde < cout) return 'Le club ne peut pas payer ces frais ($cout €).';
  m.monClub.solde -= cout;
  a
    ..zone = zone
    ..derniere = zone
    ..duree = semaines
    ..restantes = semaines
    ..rapport = 0
    ..donnees = 0;
  return null;
}

int _semainesRedaction(int donnees, int vitesse, bool analyste) =>
    max(1, (donnees / (analyste ? 50 + vitesse * 6 : 25 + vitesse * 3)).ceil());

void avancerCellule(Monde m, Random r) {
  final c = m.cellule;
  // L'analyste : un seul rapport à la fois.
  final an = c.analyste;
  if (an != null && c.dossiers.isNotEmpty) {
    final d = c.dossiers.first;
    if (d.reste == 0) d.reste = _semainesRedaction(d.donnees, an.redaction, true);
    if (--d.reste <= 0) {
      c.dossiers.removeAt(0);
      _rendreRapport(m, r, d.zone, d.recruteur, d.duree, d.donnees, (d.oeil * 2 + an.oeil) / 3, d.jeunes);
    }
  }
  for (final a in c.recruteurs.where((a) => a.zone != null)) {
    if (a.restantes > 0) {
      a.restantes--;
      a.donnees += 14 + a.reseau * 2 + m.monClub.palier(Inst.recrutement) * 5;
      if (a.restantes > 0) continue;
      if (an != null) {
        c.dossiers.add(Dossier(a.zone!, a.nom, a.duree, a.donnees, a.oeil, a.jeunes));
        a.zone = null;
      } else {
        a.rapport = _semainesRedaction(a.donnees, a.redaction, false);
      }
    } else if (--a.rapport <= 0) {
      final z = a.zone!;
      a.zone = null;
      _rendreRapport(m, r, z, a.nom, a.duree, a.donnees, a.oeil.toDouble(), a.jeunes);
    }
  }
  // Plus d'analyste (départ, changement de club) : ses dossiers sont rendus tels quels.
  if (an == null && c.dossiers.isNotEmpty) {
    final d = c.dossiers.removeAt(0);
    _rendreRapport(m, r, d.zone, d.recruteur, d.duree, d.donnees, d.oeil.toDouble(), d.jeunes);
  }
}

void _rendreRapport(Monde m, Random r, String zone, String qui, int duree, int donnees, double oeil, int jeunes) {
  final niv = m.niveauClub(m.moi), ref = noteDuNiveau(niv), k = zone.substring(1);
  final trouves = <(Joueur, Club?)>[];
  final clubs = [
    for (final x in m.clubs)
      if (x.idx != m.moi && (zone[0] == 'P' ? x.pays == k : x.pays == 'FRA' && (zone[0] == 'C' ? x.comite : x.ligue) == int.parse(k))) x
  ]..shuffle(r);
  // Trop fort pour nous, il ne viendrait pas : inutile de le noter.
  bool accessible(Joueur j) => niveauDeNote(j.note) + 3 >= niv;
  for (final x in clubs.take((donnees / 15).ceil())) {
    if (zone[0] == 'P' && niv > 2) break; // amateurs : on cherche hors des championnats pros
    for (final j in effectifVisible(m, x)) {
      if (accessible(j)) trouves.add((j, x));
    }
    if (x.pays != 'FRA') continue;
    // Chez les -18 ans, on ne note que ceux dont il pressent l'avenir.
    for (final j in jeunesDe(m, x).where((j) => j.age >= 16)) {
      if (j.potentiel >= ref + 2 && r.nextDouble() < 0.1 + jeunes / 40) trouves.add((j, x));
    }
  }
  if (zone[0] == 'P' && trouves.isEmpty && nations.containsKey(k)) {
    for (var i = 0; i < 1 + duree ~/ 2; i++) {
      final j = creerJoueur(r, ordrePostes[r.nextInt(7)], ref - 1.3 + r.nextDouble() * 2, m.saison, age: 18 + r.nextInt(13), niveauDivision: niv);
      final (_, lp, ln) = nations[k]!;
      j
        ..nation = k
        ..prenom = lp[r.nextInt(lp.length)]
        ..nom = ln[r.nextInt(ln.length)]
        ..parcours = 'Repéré à l\'étranger (${nations[k]!.$1})';
      m.libres.add(j);
      trouves.add((j, null));
    }
  }
  double interet(Joueur j) => j.note + (j.age <= 22 ? (j.potentiel - j.note) * jeunes / 25 : 0) - (j.age > 31 ? 1 : 0) + (r.nextDouble() - 0.5) * (20 - oeil) / 5;
  final notes = {for (final (j, _) in trouves) j: interet(j)};
  trouves.sort((a, b) => notes[b.$1]!.compareTo(notes[a.$1]!));
  final top = trouves.take(3 + duree).toList();
  // Le jeune passé entre les mailles de la détection fédérale : très rare.
  if (zone[0] != 'P' && clubs.isNotEmpty && r.nextDouble() < 0.0025 * duree * (0.5 + jeunes / 15)) {
    final petits = clubs.where((x) => m.niveauClub(x.idx) >= 7).toList();
    if (petits.isNotEmpty) {
      final x = petits.first;
      toucher(m, x);
      final j = creerJoueur(r, ordrePostes[r.nextInt(7)], noteDuNiveau(m.niveauClub(x.idx)) - 0.5, m.saison, age: 18, niveauDivision: 9)
        ..potentiel = 15 + r.nextInt(4)
        ..parcours = 'Jamais détecté par la fédération';
      j.apprentissage = max(j.apprentissage, 13);
      x.effectif!.add(j);
      top.insert(0, (j, x));
    }
  }
  final precision = oeil >= 15 ? 0 : oeil >= 10 ? 1 : 2;
  for (final (j, x) in top) {
    if (x != null) toucher(m, x); // le club devient réel : ce joueur sera toujours là au prochain chargement
    final avant = m.cellule.connus[j.id];
    m.cellule.connus[j.id] = avant == null ? precision : max(0, min(avant, precision) - 1);
  }
  m.message('Rapport de $qui : ${nomZoneRecrutement(m, zone)}',
      '$donnees joueurs observés en $duree semaine${duree > 1 ? 's' : ''}.\n'
      '${top.isEmpty ? 'Personne d\'intéressant pour nous.' : top.map((e) {
          final j = e.$1, f = m.cellule.connus[j.id]!;
          final marge = j.age <= 22 && j.potentiel - j.note + (r.nextDouble() - 0.5) * (20 - jeunes) / 4 >= 3;
          return '• ${j.complet}, ${nomPoste[j.poste]!.toLowerCase()}, ${j.age} ans (${e.$2?.nom ?? 'sans club'}) : '
              '${f == 0 ? '' : 'environ '}${texteEtoiles(etoilesNiveau(j.note))}${marge ? ', grosse marge de progression' : ''}';
        }).join('\n')}\n\nIls sont dans Recrutement, « Joueurs repérés ».');
}

// ------------------------------------------------------------------ ce que je connais

bool clubConnu(Monde m, Club c) {
  if (c.idx == m.moi || (c.pays == 'FRA' && m.niveauClub(c.idx) <= 2)) return true;
  if (!m.place.containsKey(m.monEquipe)) return false;
  return m.pouleDe(m.monEquipe).equipes.any((e) => m.equipes[e].club == c.idx);
}

// Un joueur libre ne se fait connaître que près de chez lui.
bool joueurConnu(Monde m, Joueur j, Club? c) {
  if (m.cellule.connus.containsKey(j.id) || m.suivis.contains(j.id)) return true;
  if (c != null) return clubConnu(m, c);
  final (la, lo) = domicile(m, j);
  return pleinTemps(m.niveauClub(m.moi)) || distanceKm(la, lo, m.monClub.lat, m.monClub.lon) <= 80;
}
