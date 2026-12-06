// Les supporters et la vie du vestiaire : satisfaction, ambiance, abonnés, attentes ;
// conflits entre joueurs ou avec l'entraîneur.
import 'dart:math';
import 'joueur.dart';
import 'club.dart';
import 'monde.dart';

// ------------------------------------------------------------------ supporters

class Supporters {
  int satisfaction = 55; // 0 à 100
  int ambiance = 50; // 0 à 100 : pèse sur l'avantage du terrain
  int abonnes = 0;
  int record = 0;
  final List<int> affluences = []; // matchs à domicile de la saison
  String attente = ''; // ce que les supporters attendent cette saison
  int typeAttente = 0; // 0 derby, 1 jeunes du club, 2 haut de tableau, 3 beau jeu
  int progresAttente = 0;

  Map<String, dynamic> versJson() => {
        's': satisfaction, 'a': ambiance, 'ab': abonnes, 'r': record, 'af': affluences,
        'at': attente, 'ta': typeAttente, 'pa': progresAttente,
      };
  static Supporters depuisJson(Map<String, dynamic>? j) {
    final s = Supporters();
    if (j == null) return s;
    s.satisfaction = j['s'];
    s.ambiance = j['a'];
    s.abonnes = j['ab'];
    s.record = j['r'];
    s.affluences.addAll(List<int>.from(j['af']));
    s.attente = j['at'];
    s.typeAttente = j['ta'];
    s.progresAttente = j['pa'];
    return s;
  }

  int get moyenne => affluences.isEmpty ? 0 : affluences.reduce((a, b) => a + b) ~/ affluences.length;

  // Avantage du terrain : une salle chaude pousse l'équipe.
  double get bonusDomicile => 0.008 + ambiance / 100 * 0.02;

  // Effet sur l'affluence.
  double get attrait => 0.7 + satisfaction / 100 * 0.6;
}

String nomSupporters(Club c) => 'Les supporters de ${c.ville ?? c.nom}';

void nouvelleSaisonSupporters(Monde m, Random r) {
  final s = m.supporters;
  final c = m.monClub;
  s.affluences.clear();
  s.progresAttente = 0;
  s.typeAttente = r.nextInt(4);
  s.attente = switch (s.typeAttente) {
    0 => 'Gagner les derbys contre les clubs voisins.',
    1 => 'Voir des jeunes du club jouer régulièrement.',
    2 => 'Finir dans la première moitié du classement.',
    _ => 'Du beau jeu : des gestes, des buts, du spectacle.',
  };
  // Les abonnements se vendent avant la reprise.
  final niv = m.niveauClub(m.moi);
  final cap = capaciteSalle[c.palier(Inst.salle)];
  // Peu d'abonnés chez les amateurs, bien plus chez les pros.
  final part = niv <= 2 ? 0.25 + s.satisfaction / 100 * 0.35 : niv <= 5 ? 0.08 + s.satisfaction / 100 * 0.15 : 0.02 + s.satisfaction / 100 * 0.06;
  s.abonnes = (cap * part).round();
  final prixAbo = (c.prixPlace ?? (niv <= 2 ? 15 : niv <= 5 ? 8 : niv <= 8 ? 5 : 3)) * 6;
  c.solde += s.abonnes * prixAbo;
  m.message('Campagne d\'abonnements', '${s.abonnes} abonnés cette saison (${s.abonnes * prixAbo} €). '
      'Attente des supporters : ${s.attente}');
}

// Après chaque match de mon équipe.
void supportersApresMatch(Monde m, {required bool domicile, required int pour, required int contre,
    required bool derby, int spectateurs = 0, int jeunesAlignes = 0, int gestes = 0}) {
  final s = m.supporters;
  var d = pour > contre ? 3 : pour == contre ? 0 : -3;
  if (derby) d *= 2;
  if ((pour - contre).abs() >= 8) d += pour > contre ? 2 : -2;
  switch (s.typeAttente) {
    case 0:
      if (derby && pour > contre) s.progresAttente++;
    case 1:
      if (jeunesAlignes >= 2) s.progresAttente++;
    case 3:
      if (gestes >= 2 || pour >= 32) s.progresAttente++;
  }
  s.satisfaction = (s.satisfaction + d).clamp(0, 100);
  if (domicile) {
    s.ambiance = (s.ambiance + (pour > contre ? 4 : -2) + (derby ? 5 : 0)).clamp(0, 100);
    s.affluences.add(spectateurs);
    s.record = max(s.record, spectateurs);
  }
  s.ambiance += ((s.satisfaction - s.ambiance) * 0.1).round();
}

void supportersFinDeSaison(Monde m, int rang, int taille, List<String> lignes) {
  final s = m.supporters;
  final ok = switch (s.typeAttente) {
    0 => s.progresAttente >= 1,
    1 => s.progresAttente >= 8,
    2 => rang <= taille / 2,
    _ => s.progresAttente >= 6,
  };
  s.satisfaction = (s.satisfaction + (ok ? 10 : -8)).clamp(0, 100);
  lignes.add(ok
      ? 'Les supporters sont contents : leur attente (« ${s.attente} ») a été comblée.'
      : 'Les supporters sont déçus : « ${s.attente} » n\'a pas été tenu.');
}

// Un prix des places trop élevé, une star vendue : les supporters grognent.
void supportersRaler(Monde m, int points, String raison) {
  m.supporters.satisfaction = (m.supporters.satisfaction - points).clamp(0, 100);
  m.message('Les supporters grognent', raison);
}

// ------------------------------------------------------------------ conflits

class Conflit {
  final int type; // 0 entre deux joueurs, 1 joueur contre l'entraîneur
  final int j1, j2;
  final String texte;
  Conflit(this.type, this.j1, this.j2, this.texte);
  List versJson() => [type, j1, j2, texte];
}

void conflitsDeLaSemaine(Monde m, Random r) {
  if (m.conflits.length >= 2) return;
  final c = m.monClub;
  final eff = c.effectif!;
  if (eff.length < 4) return;
  final caracteriels = eff.where((j) => j.perso == Personnalite.teteBrulee || j.perso == Personnalite.mercenaire).length;
  final malheureux = eff.where((j) => j.moral < 30).toList();
  // Entre deux joueurs : plus fréquent si le groupe est peu soudé et s'il y a des têtes brûlées.
  final p1 = 0.01 + caracteriels * 0.012 + max(0, 60 - c.cohesion) * 0.001;
  if (r.nextDouble() < p1) {
    final a = eff[r.nextInt(eff.length)];
    var b = eff[r.nextInt(eff.length)];
    if (a != b) {
      final motif = ['un tacle appuyé à l\'entraînement', 'une passe ratée en match', 'une histoire de temps de jeu',
        'une remarque dans le vestiaire', 'une question de place dans le bus'][r.nextInt(5)];
      for (final j in [a, b]) {
        j.moral = max(0, j.moral - 8);
      }
      c.cohesion = max(0, c.cohesion - 6);
      m.conflits.add(Conflit(0, a.id, b.id, '${a.complet} et ${b.complet} se sont accrochés après $motif.'));
      m.message('Tension dans le vestiaire', m.conflits.last.texte);
      return;
    }
  }
  // Un joueur malheureux s'en prend à l'entraîneur.
  if (malheureux.isNotEmpty && r.nextDouble() < 0.08 * malheureux.length) {
    final j = malheureux[r.nextInt(malheureux.length)];
    m.conflits.add(Conflit(1, j.id, -1,
        '${j.complet} critique ouvertement vos choix : il ne comprend pas son temps de jeu.'));
    m.message('Un joueur conteste', m.conflits.last.texte);
  }
}

// Réponses possibles et leurs effets.
List<String> reponsesConflit(Conflit k) => k.type == 0
    ? ['Sanctionner les deux', 'Les réunir pour en parler', 'Laisser faire']
    : ['Le mettre à l\'écart', 'Lui expliquer en tête-à-tête', 'Lui donner sa chance au prochain match'];

String resoudreConflit(Monde m, Conflit k, int choix, Random r) {
  m.conflits.remove(k);
  final c = m.monClub;
  final eff = c.effectif!;
  final a = eff.where((j) => j.id == k.j1).firstOrNull;
  final b = eff.where((j) => j.id == k.j2).firstOrNull;
  if (a == null) return 'Le joueur n\'est plus au club.';
  // Un capitaine leader ou un adjoint aident à apaiser.
  final cap = eff.where((j) => j.id == c.capitaine).firstOrNull;
  final aide = (cap?.v(Attr.leadership) ?? 8) / 20 * 0.5 + c.effet(Role.adjoint) * 0.3;
  if (k.type == 0) {
    switch (choix) {
      case 0:
        for (final j in [a, if (b != null) b]) {
          j.moral = max(0, j.moral - 5);
        }
        c.cohesion = min(100, c.cohesion + 4);
        return 'Sanction posée : le groupe a compris que l\'entraîneur ne laisse rien passer.';
      case 1:
        if (r.nextDouble() < 0.45 + aide) {
          for (final j in [a, if (b != null) b]) {
            j.moral = min(100, j.moral + 8);
          }
          c.cohesion = min(100, c.cohesion + 6);
          return 'La discussion a porté ses fruits : ils se sont serré la main.';
        }
        c.cohesion = max(0, c.cohesion - 3);
        return 'La réunion tourne court : la tension reste palpable.';
      default:
        if (r.nextDouble() < 0.5) {
          c.cohesion = max(0, c.cohesion - 6);
          return 'L\'affaire s\'envenime : le vestiaire se divise.';
        }
        return 'Avec le temps, l\'histoire se tasse d\'elle-même.';
    }
  }
  switch (choix) {
    case 0:
      a.moral = max(0, a.moral - 15);
      a.reserve = true;
      c.cohesion = min(100, c.cohesion + 2);
      if (a.perso == Personnalite.mercenaire || a.perso == Personnalite.teteBrulee) a.aVendre = true;
      return '${a.complet} est écarté du groupe${a.aVendre ? ' et demande à partir' : ''}.';
    case 1:
      if (r.nextDouble() < 0.5 + aide) {
        a.moral = min(100, a.moral + 15);
        return '${a.complet} a entendu vos arguments et promet de travailler pour gagner sa place.';
      }
      a.moral = max(0, a.moral - 5);
      return '${a.complet} ressort de l\'entretien toujours aussi amer.';
    default:
      c.titulaires.removeWhere((id) => eff.any((j) => j.id == id && j.poste == a.poste));
      c.titulaires.add(a.id);
      a.moral = min(100, a.moral + 20);
      return '${a.complet} sera titulaire au prochain match. À lui de saisir sa chance.';
  }
}
