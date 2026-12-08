// Création d'une nouvelle partie à partir de la pyramide FFHB (assets/monde.json).
import 'dart:math';
import 'joueur.dart';
import 'club.dart';
import 'monde.dart';
import 'extras.dart';
import 'amateurs.dart';
import 'cellule.dart';
import 'jeunes.dart';
import 'supporters.dart';
import 'europe.dart';

// Monde « léger » : seulement la pyramide, pour l'écran de choix du club.
Monde creerMondeLeger(Map<String, dynamic> d) => _structure(d, 0, 0, Random(0));

Monde _structure(Map<String, dynamic> d, int moi, int graine, Random r) {
  final nomsLigues = [for (final l in d['ligues']) l[0] as String];
  final nomsComites = [for (final c in d['comites']) c[0] as String];
  final clubs = <Club>[];
  for (var i = 0; i < (d['clubs'] as List).length; i++) {
    final c = d['clubs'][i];
    clubs.add(Club(i, c[0], c[1], c[2], c[3], (c[4] as num).toDouble(), (c[5] as num).toDouble(),
        r.nextInt(1 << 30), 0));
  }
  final equipes = <EquipeJeu>[
    for (final e in d['equipes']) EquipeJeu(e[0], e[1], 0),
  ];
  for (var i = 0; i < clubs.length; i++) {
    final c = d['clubs'][i] as List;
    if (c.length > 6) {
      clubs[i].pays = c[6];
      clubs[i].bonusForce = (c[7] as num).toDouble();
    }
  }
  final divisions = <Division>[
    for (final x in d['divisions'])
      Division(x['niveau'], x['nom'], x['ligue'], x['comite'], [
        for (final p in x['poules']) Poule(p['nom'], List<int>.from(p['e'])),
      ])..pays = x['pays'] ?? 'FRA',
  ];
  final saison = int.parse(RegExp(r'(\d{4})').firstMatch(d['saison'])!.group(1)!);
  return Monde(nomsLigues, nomsComites, clubs, equipes, divisions, moi, graine, saison);
}

Monde creerMonde(Map<String, dynamic> d, int moi, int graine) {
  final r = Random(graine);
  final m = _structure(d, moi, graine, r);
  final clubs = m.clubs, equipes = m.equipes, saison = m.saison;

  // Force de chaque équipe : celle de son niveau, plus un écart propre au club.
  final ecartClub = [for (var i = 0; i < clubs.length; i++) (r.nextDouble() - 0.5) * 1.4];
  for (var e = 0; e < equipes.length; e++) {
    final niv = m.niveauDe(e);
    equipes[e].force = noteDuNiveau(niv) + ecartClub[equipes[e].club] + clubs[equipes[e].club].bonusForce;
  }
  for (final c in clubs) {
    final niv = m.niveauClub(c.idx);
    c.reputation = (100 - niv * 7 + r.nextInt(10)).clamp(1, 100);
    _equiperClub(m, c, niv, r);
  }
  m.nouveauxCalendriers(r);
  m.coupe = nouvelleCoupe(m);
  qualifierEurope(m, r);

  // Mon club et les clubs de ma poule : effectifs fabriqués tout de suite.
  for (final e in m.pouleDe(m.monEquipe).equipes) {
    m.effectifDe(m.equipes[e].club);
  }
  final mon = m.monClub;
  final niv = m.niveauClub(moi);
  for (final s in Systeme.values) {
    mon.autoDef[s] = s == mon.tactique.defense ? maitriseDeBase(niv, mon.graine) : 20 + r.nextInt(15);
  }
  for (final s in Style.values) {
    mon.autoAtt[s] = s == mon.tactique.style ? maitriseDeBase(niv, mon.graine) : 20 + r.nextInt(15);
  }
  for (final role in rolesPossibles(niv)) {
    if (r.nextDouble() < 0.6) mon.staff.add(creerMembre(r, role, niv, saison));
  }
  // Un marché de joueurs libres et de membres de staff disponibles.
  for (var i = 0; i < 120; i++) {
    final n = 1 + r.nextInt(12);
    final j = creerJoueur(r, ordrePostes[r.nextInt(7)], noteDuNiveau(n) - 0.5, saison, niveauDivision: n);
    j.salaire = salaireJoueur(j, n, r);
    m.libres.add(j);
  }
  for (var i = 0; i < 40; i++) {
    m.staffLibre.add(creerMembre(r, Role.values[r.nextInt(Role.values.length)],
        1 + r.nextInt(12), saison));
  }
  amorcerCellule(m);
  completerJeunes(m);
  m.objectif = objectifSaison(m);
  nouvelleSaisonSupporters(m, r);
  m.message('Bienvenue au club',
      'Le président de ${mon.nom} vous souhaite la bienvenue. Objectif de la saison : '
      '${m.objectif}. Bon courage, coach !');
  return m;
}

void _equiperClub(Monde m, Club c, int niv, Random r) {
  final budget = budgetTypique(niv) * (0.8 + r.nextDouble() * 0.4);
  final nbSponsors = niv <= 2 ? 8 : niv <= 5 ? 5 : niv <= 8 ? 3 : 2;
  for (var i = 0; i < nbSponsors; i++) {
    c.sponsors.add(creerSponsor(r, c.ville ?? c.nom, niv, m.saison));
  }
  c.solde = budget * (0.05 + r.nextDouble() * 0.15);
  c.inst[Inst.salle.index] = niv <= 1 ? 5 : niv <= 2 ? 4 : niv <= 4 ? 3 : niv <= 7 ? 2 : niv <= 10 ? 1 : 0;
  c.inst[Inst.parking.index] = niv <= 3 ? 3 : niv <= 7 ? 1 : 0;
  c.inst[Inst.musculation.index] = niv <= 2 ? 4 : niv <= 4 ? 2 : niv <= 6 ? 1 : 0;
  c.inst[Inst.infirmerie.index] = niv <= 2 ? 3 : niv <= 4 ? 1 : 0;
  c.inst[Inst.formation.index] = niv <= 2 ? 3 : niv <= 4 ? 1 : 0;
  c.inst[Inst.buvette.index] = niv <= 2 ? 3 : niv <= 6 ? 1 : 0;
  c.inst[Inst.recrutement.index] = niv <= 2 ? 2 : niv <= 4 ? 1 : 0;
  c.tactique = Tactique(Systeme.values[r.nextInt(3)]);
  // La mairie soutient le club et peut proposer un emploi municipal à un joueur.
  if (niv >= 3) c.sponsors.add(emploiMairie(m.saison));
}

int _prochainMembre = 1;

Membre creerMembre(Random r, Role role, int niveau, int saison, {Joueur? ancien}) {
  final comp = ancien != null
      ? _competenceAncien(ancien, role, r)
      : (noteDuNiveau(niveau) + (r.nextDouble() - 0.3) * 6).round().clamp(1, 20);
  return Membre(
    _prochainMembre++,
    ancien?.prenom ?? prenoms[r.nextInt(prenoms.length)],
    ancien?.nom ?? noms[r.nextInt(noms.length)],
    role,
    comp,
    ancien?.age ?? 28 + r.nextInt(35),
    salaireStaff(comp, niveau),
    saison + 1 + r.nextInt(2),
    ancienJoueur: ancien != null,
  );
}

int _competenceAncien(Joueur j, Role role, Random r) {
  final mental = (j.v(Attr.vision) + j.v(Attr.leadership) + j.v(Attr.sangFroid)) / 3;
  final base = role == Role.gardiens && j.poste == Poste.gb
      ? (j.note + mental) / 2 + 1
      : role == Role.preparateur
          ? (j.v(Attr.endurance) + j.v(Attr.force) + mental) / 3
          : (j.note + mental * 2) / 3;
  return (base + r.nextDouble() * 3 - 1).round().clamp(1, 20);
}

String objectifSaison(Monde m) {
  final e = m.monEquipe;
  final p = m.pouleDe(e);
  final forces = [for (final x in p.equipes) m.forceReelle(x)]..sort((a, b) => b.compareTo(a));
  final rang = forces.indexOf(m.forceReelle(e)) + 1;
  final n = p.equipes.length;
  if (rang <= 2) return 'jouer la montée';
  if (rang <= n ~/ 2) return 'finir dans la première moitié du classement';
  return 'assurer le maintien';
}
