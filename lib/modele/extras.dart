// Ce qui fait vivre une saison autour du championnat : Coupe de France, offres des autres
// clubs pour mes joueurs, fenêtres de mutations, staff qui vieillit, historique.
import 'dart:math';
import 'coupes.dart';
import 'dates.dart';
import 'joueur.dart';
import 'club.dart';
import 'monde.dart';
import 'vie.dart';
import 'transferts.dart';
import '../moteur.dart' show Match;

// ------------------------------------------------------------------ fenêtres de mutations

// Les joueurs sous contrat ne changent de club qu'en début de saison ou à mi-saison.
bool fenetreOuverte(Monde m) {
  final mi = m.nbJournees ~/ 2;
  return m.prepa > 0 || m.semaine <= 3 || (m.semaine >= mi - 1 && m.semaine <= mi + 1);
}

String texteFenetre(Monde m) {
  final mi = m.nbJournees ~/ 2;
  return fenetreOuverte(m)
      ? 'Période de mutations ouverte.'
      : 'Période de mutations fermée (réouverture ${m.semaine < mi - 1 ? 'vers le ${dateLongue(dateSemaine(m, mi - 1))}' : 'en fin de saison'}) : '
          'seuls les joueurs libres peuvent signer.';
}

// ------------------------------------------------------------------ offres reçues

class Offre {
  final int joueur; // id
  final int club; // club acheteur
  final int indemnite;
  Offre(this.joueur, this.club, this.indemnite);
  List versJson() => [joueur, club, indemnite];
}

void offresDesAutres(Monde m, Random r) {
  if (!fenetreOuverte(m)) return;
  final monNiv = m.niveauClub(m.moi);
  final eff = m.effectifDe(m.moi);
  for (final j in eff) {
    if (m.offres.any((o) => o.joueur == j.id)) continue;
    // Un joueur nettement au-dessus du niveau du club attire les convoitises.
    final ecart = j.note - noteDuNiveau(monNiv);
    if (j.aVendre) {
      if (r.nextDouble() > 0.2) continue;
    } else if (ecart < 1.5 || r.nextDouble() > 0.04 * ecart) {
      continue;
    }
    final cibleNiv = j.aVendre
        ? (monNiv + (ecart > 0 ? -1 : 1) * r.nextInt(2)).clamp(1, 13)
        : max(1, monNiv - 1 - r.nextInt(2));
    final candidats = <int>[];
    for (var e = 0; e < m.equipes.length; e++) {
      if (m.equipes[e].numero != 1 || m.equipes[e].club == m.moi) continue;
      if (m.niveauDe(e) != cibleNiv) continue;
      final c = m.clubs[m.equipes[e].club];
      // Les amateurs ne vont pas loin (sauf avec un emploi : les clubs plus riches en ont).
      if (!pleinTemps(cibleNiv) && distanceKm(c.lat, c.lon, m.monClub.lat, m.monClub.lon) > 120) continue;
      candidats.add(c.idx);
    }
    if (candidats.isEmpty) continue;
    final acheteur = candidats[r.nextInt(candidats.length)];
    final indem = cibleNiv <= 4 ? max(500, (j.valeur(cibleNiv) * (j.aVendre ? 0.8 : 1)).round()) : 150;
    m.offres.add(Offre(j.id, acheteur, indem));
    m.message('Offre pour ${j.complet}',
        '${m.clubs[acheteur].nom} (niveau $cibleNiv) veut recruter ${j.complet} et propose ${indem} €. '
        'Réponds depuis l\'accueil.');
  }
}

void accepterOffre(Monde m, Offre o, Random r) {
  m.offres.remove(o);
  final eff = m.effectifDe(m.moi);
  final j = eff.where((x) => x.id == o.joueur).firstOrNull;
  if (j == null) return;
  eff.remove(j);
  m.monClub.titulaires.remove(j.id);
  j.emploi = false;
  m.monClub.solde += o.indemnite;
  final acheteur = m.clubs[o.club];
  toucher(m, acheteur);
  acheteur.effectif!.add(j);
  j.salaire = salaireJoueur(j, m.niveauClub(o.club), r);
  j.finContrat = m.saison + 2;
  m.message('Départ : ${j.complet}', '${j.complet} rejoint ${acheteur.nom}. Le club encaisse ${o.indemnite} €.');
}

void refuserOffre(Monde m, Offre o) {
  m.offres.remove(o);
  final j = m.effectifDe(m.moi).where((x) => x.id == o.joueur).firstOrNull;
  if (j == null) return;
  final ambitieux = j.perso == Personnalite.mercenaire ||
      j.perso == Personnalite.talentueux ||
      j.perso == Personnalite.competiteur;
  if (ambitieux) {
    j.moral = max(0, j.moral - 20);
    m.message('${j.complet} est déçu', 'Il espérait rejoindre ${m.clubs[o.club].nom}. Son moral baisse.');
  }
}

// ------------------------------------------------------------------ Coupe de France

class Coupe {
  List<int> restants; // équipes encore qualifiées
  int tour = 0;
  final List<List<Rencontre>> tours = [];
  List<Rencontre>? tirage; // matchs tirés au sort du tour en cours
  Coupe(this.restants);
  Map<String, dynamic> versJson() => {
        'r': restants,
        if (tirage != null) 'ti': [for (final x in tirage!) x.versJson()],
        't': tour,
        'h': [for (final t in tours) [for (final x in t) x.versJson()]],
      };
  static Coupe depuisJson(Map<String, dynamic> j) => Coupe(List<int>.from(j['r']))
    ..tour = j['t']
    ..tirage = j['ti'] == null ? null : [for (final x in j['ti']) Rencontre(x[0], x[1], x[2], x[3])]
    ..tours.addAll([
      for (final t in j['h']) [for (final x in t) Rencontre(x[0], x[1], x[2], x[3])]
    ]);
}

Coupe nouvelleCoupe(Monde m) => Coupe([
      for (var e = 0; e < m.equipes.length; e++)
        if (m.equipes[e].numero == 1 && m.place.containsKey(e) && m.active(m.place[e]!.$1, m.place[e]!.$2) &&
            m.clubs[m.equipes[e].club].pays == m.monClub.pays) e
    ]);

// Semaines de coupe, réparties sur la saison.
List<int> semainesCoupe(Monde m, int nbTours) {
  final n = m.nbJournees;
  return [for (var i = 0; i < nbTours; i++) max(1, ((i + 1) * n / (nbTours + 1)).round())];
}

int nbToursCoupe(int equipes) => (log(equipes) / ln2).ceil();

String nomTour(int restants, int tour) => restants <= 2
    ? 'finale'
    : restants <= 4
        ? 'demi-finales'
        : restants <= 8
            ? 'quarts de finale'
            : restants <= 16
                ? 'huitièmes de finale'
                : '${tour + 1}${tour == 0 ? 'er' : 'e'} tour';

// Le tirage au sort du tour : l'équipe de la division la plus basse reçoit.
List<Rencontre> rencontresCoupe(Monde m, Random r) {
  final c = m.coupe!;
  if (c.tirage != null) return c.tirage!;
  final l = [...c.restants]..shuffle(r);
  return c.tirage = [
    for (var i = 0; i + 1 < l.length; i += 2)
      m.niveauDe(l[i + 1]) > m.niveauDe(l[i]) ? Rencontre(l[i + 1], l[i]) : Rencontre(l[i], l[i + 1]),
  ];
}

// Joue le tour de coupe de la semaine, s'il y en a un.
void tourDeCoupe(Monde m, Random r) {
  final c = m.coupe;
  if (c == null || c.restants.length < 2) return;
  final semaines = semainesCoupe(m, nbToursCoupe(nouvelleCoupe(m).restants.length));
  if (c.tour >= semaines.length || semaines[c.tour] != m.semaine) return;
  final tires = rencontresCoupe(m, r);
  final qualifies = <int>[...c.restants.where((e) => !tires.any((x) => x.concerne(e)))]; // exempt
  final matchs = <Rencontre>[];
  final nom = nomTour(c.restants.length, c.tour);
  for (final rc in tires) {
    final d = rc.dom, e = rc.ext;
    int bd, be;
    Match? mien;
    var sept = '';
    if (rc.concerne(m.monEquipe)) {
      final match = mien = matchDeCoupe(m, d, e, r);
      enregistrerMatch(m, match, r);
      bd = match.scoreA;
      be = match.scoreB;
    } else {
      (bd, be) = Monde.scoreRapide(m.forceReelle(d), m.forceReelle(e), r);
    }
    rc.bd = bd;
    rc.be = be;
    var gagnant = bd > be ? d : bd < be ? e : -1;
    if (gagnant < 0 && mien != null) {
      final (a, texte) = seance7(m, mien, r);
      gagnant = a ? d : e;
      sept = texte;
    } else if (gagnant < 0) {
      // Séance de jets de 7 m : un peu de hasard, un peu de talent.
      final pd = 0.5 + (m.forceReelle(d) - m.forceReelle(e)) * 0.04;
      gagnant = r.nextDouble() < pd ? d : e;
    }
    qualifies.add(gagnant);
    matchs.add(rc);
    if (rc.concerne(m.monEquipe)) {
      final moi = m.monEquipe;
      final adv = rc.dom == moi ? rc.ext : rc.dom;
      final gagne = gagnant == moi;
      m.message('Coupe de France ($nom) : ${gagne ? 'qualifiés !' : 'éliminés'}',
          '${m.nomEquipe(rc.dom)} ${rc.bd} - ${rc.be} ${m.nomEquipe(rc.ext)}'
          '${bd == be ? ' ($sept)' : ''}. ${gagne ? 'Prochain tour à venir.' : 'Fin de l\'aventure contre ${m.nomEquipe(adv)}.'}');
      if (gagne) m.monClub.solde += 300.0 * (c.tour + 1);
    }
  }
  c.tours.add(matchs);
  c.restants = qualifies;
  c.tirage = null;
  c.tour++;
  if (qualifies.length == 1) {
    final v = qualifies.first;
    m.message('Coupe de France', '${m.nomEquipe(v)} remporte la Coupe de France !');
    m.historique.add('${m.saison}-${m.saison + 1} : Coupe de France remportée par ${m.nomEquipe(v)}');
    if (v == m.monEquipe) {
      m.monClub.palmares.add('${m.saison}-${m.saison + 1} : vainqueur de la Coupe de France');
      m.confiance = min(100, m.confiance + 30);
    }
  }
}

// ------------------------------------------------------------------ staff qui vieillit

void staffFinDeSaison(Monde m, Random r) {
  final c = m.monClub;
  for (final s in [...c.staff]) {
    s.age++;
    if (s.age < 45 && r.nextDouble() < 0.4) s.competence = min(20, s.competence + 1);
    if (s.age > 60 && r.nextDouble() < 0.3) s.competence = max(1, s.competence - 1);
    if (s.age >= 65 && r.nextDouble() < 0.35) {
      c.staff.remove(s);
      m.message('Départ à la retraite', '${s.complet} (${nomRole[s.role]!.toLowerCase()}) prend sa retraite.');
    } else if (s.finContrat <= m.saison) {
      s.finContrat = m.saison + 2;
    }
  }
  for (final s in m.staffLibre) {
    s.age++;
  }
  m.staffLibre.removeWhere((s) => s.age >= 68);
}

// ------------------------------------------------------------------ historique

void noterHistorique(Monde m) {
  for (final d in m.divisions.where((d) => d.niveau <= (d.pays == 'FRA' ? 3 : 1))) {
    for (final p in d.poules) {
      final cl = m.classement(p);
      if (cl.isEmpty) continue;
      m.historique.add('${m.saison}-${m.saison + 1} : ${m.nomEquipe(cl.first.equipe)} champion de ${d.nom}'
          '${d.poules.length > 1 ? ' (${p.nom})' : ''}');
    }
  }
  if (m.historique.length > 300) m.historique.removeRange(0, m.historique.length - 300);
}
