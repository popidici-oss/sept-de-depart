// Tous les matchs de mon équipe dans la saison : championnat, Coupe de France, coupes d'Europe.
import 'europe.dart';
import 'extras.dart';
import 'monde.dart';

enum Competition { championnat, coupe, europe }

class MatchCalendrier {
  final int semaine;
  final Competition competition;
  final String tour;
  final Rencontre? r; // null : adversaire pas encore connu
  final bool? gagne; // seulement pour un match de coupe nul, décidé aux jets de 7 m
  const MatchCalendrier(this.semaine, this.competition, this.tour, this.r, {this.gagne});
}

// Les trêves de la saison, placées entre deux journées de mon championnat.
class Treve {
  final String nom;
  final int apres; // après cette journée
  final int semaines;
  const Treve(this.nom, this.apres, this.semaines);
}

List<Treve> trevesDe(Monde m) {
  if (!m.place.containsKey(m.monEquipe)) return const [];
  final n = m.pouleDe(m.monEquipe).journees.length;
  if (n < 4) return const [];
  return [
    if (n >= 12) Treve('Trêve de la Toussaint', n ~/ 4, 2),
    Treve('Trêve de Noël', n ~/ 2, 3),
    if (n >= 12) Treve('Trêve d\'hiver', 3 * n ~/ 4, 2),
  ];
}

Treve? treveEnCours(Monde m) => m.treve <= 0 ? null : trevesDe(m).where((t) => t.apres == m.semaine).firstOrNull ?? Treve('Trêve', m.semaine, m.treve);

// Nombre de semaines sans aucun match devant moi (championnat et coupes).
int semainesSansMatch(Monde m) {
  if (m.prepa > 0) return m.prepa;
  if (m.treve > 0) return m.treve;
  if (m.saisonFinie || m.semaine == 0) return 0;
  final prochain = monCalendrier(m).where((x) => x.semaine > m.semaine).map((x) => x.semaine).firstOrNull ?? m.nbJournees + 1;
  return prochain - m.semaine - 1;
}

List<MatchCalendrier> monCalendrier(Monde m) {
  final moi = m.monEquipe;
  final res = <MatchCalendrier>[];
  if (m.place.containsKey(moi)) {
    final journees = m.pouleDe(moi).journees;
    for (var j = 0; j < journees.length; j++) {
      for (final r in journees[j].where((x) => x.concerne(moi))) {
        res.add(MatchCalendrier(j + 1, Competition.championnat, 'Journée ${j + 1}', r));
      }
    }
  }
  String maj(String t) => t[0].toUpperCase() + t.substring(1);
  final c = m.coupe;
  if (c != null) {
    var n = nouvelleCoupe(m).restants.length;
    final semaines = semainesCoupe(m, nbToursCoupe(n));
    for (var i = 0; i < semaines.length; i++) {
      final nom = maj(nomTour(i == c.tour ? c.restants.length : n, i));
      if (i < c.tours.length) {
        for (final r in c.tours[i].where((x) => x.concerne(moi))) {
          final suite = c.restants.contains(moi) || c.tours.skip(i + 1).any((t) => t.any((x) => x.concerne(moi)));
          res.add(MatchCalendrier(semaines[i], Competition.coupe, nom, r, gagne: r.bd == r.be ? suite : null));
        }
      } else if (i == c.tour && c.restants.length >= 2 && c.restants.contains(moi) && (semaines[i] > m.semaine || m.coupesEnAttente && semaines[i] == m.semaine)) {
        final tire = semaines[i] == m.semaine ? c.tirage : null;
        final k = tire?.indexWhere((x) => x.concerne(moi)) ?? -1;
        res.add(MatchCalendrier(semaines[i], Competition.coupe, nom, k < 0 ? null : tire![k]));
      }
      n = (n + 1) ~/ 2;
    }
  }
  for (var ic = 0; ic < m.europe.length; ic++) {
    final e = m.europe[ic];
    final dates = semainesEurope(m, ic);
    final court = ic == 0 ? 'Champions' : 'Coupe des clubs';
    void ajouter(int etape, String tour, Rencontre? r, {bool? gagne}) {
      if (etape < dates.length) {
        res.add(MatchCalendrier(dates[etape], Competition.europe, '$court, $tour', r, gagne: gagne));
      }
    }

    for (var k = 0; k < e.matchsGroupes.length; k++) {
      for (final r in e.matchsGroupes[k].where((x) => x.concerne(moi))) {
        ajouter(k, 'poule', r);
      }
    }
    if (e.enPoules) {
      for (var k = e.etape; k < 6; k++) {
        for (final r in rencontresPoules(e, k).where((x) => x.concerne(moi))) {
          ajouter(k, 'poule', r);
        }
      }
    }
    final debut = e.groupes.isEmpty ? 0 : 6;
    for (var k = 0; k < e.tours.length; k++) {
      for (final r in e.tours[k].where((x) => x.concerne(moi))) {
        final finale = e.tours[k].length == 1;
        ajouter(debut + k, nomTourEurope(e.tours[k].length * 2), r,
            gagne: finale && r.bd == r.be ? e.restants.contains(moi) : null);
      }
    }
    if (!e.enPoules && e.restants.length >= 2 && e.restants.contains(moi)) {
      final i = e.restants.indexOf(moi);
      final k = i.isEven ? i : i - 1;
      if (k + 1 < e.restants.length) {
        final a = e.restants[k], b = e.restants[k + 1];
        final nom = nomTourEurope(e.restants.length);
        if (!e.retour) ajouter(e.etape, nom, Rencontre(a, b));
        if (e.restants.length > 2) ajouter(e.retour ? e.etape : e.etape + 1, nom, Rencontre(b, a));
      }
    }
  }
  // Dans une même semaine, le championnat se joue avant les coupes.
  res.sort((a, b) => a.semaine != b.semaine ? a.semaine - b.semaine : a.competition.index - b.competition.index);
  return res;
}
