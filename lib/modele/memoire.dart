// La mémoire du club : chaque joueur passé par là, les records et les saisons.
import '../moteur.dart' show Match;
import 'joueur.dart';
import 'monde.dart';

class Ancien {
  final String nom;
  final Poste poste;
  final int debut;
  int fin, matchs, buts, arrets;
  Ancien(this.nom, this.poste, this.debut, this.fin, [this.matchs = 0, this.buts = 0, this.arrets = 0]);
  List versJson() => [nom, poste.index, debut, fin, matchs, buts, arrets];
  static Ancien depuisJson(List j) => Ancien(j[0], Poste.values[j[1]], j[2], j[3], j[4], j[5], j[6]);
  String get periode => debut == fin ? '$debut-${fin + 1}' : '$debut à ${fin + 1}';
  bool get gloire => matchs >= 60 || buts >= 250 || arrets >= 500;
}

class Memoire {
  final Map<int, Ancien> joueurs = {};
  final Map<String, (int, String)> records = {}; // libellé -> (valeur, détail)
  final List<String> saisons = [];
  int serie = 0; // matchs sans défaite en cours
  Map<String, dynamic> versJson() => {
        'j': joueurs.map((k, v) => MapEntry('$k', v.versJson())),
        'r': records.map((k, v) => MapEntry(k, [v.$1, v.$2])),
        's': saisons, 'i': serie,
      };
  void charger(Map<String, dynamic> j) {
    (j['j'] as Map).forEach((k, v) => joueurs[int.parse(k)] = Ancien.depuisJson(v));
    (j['r'] as Map).forEach((k, v) => records[k] = (v[0], v[1]));
    saisons.addAll(List<String>.from(j['s']));
    serie = j['i'];
  }

  void record(String nom, int valeur, String detail) {
    if (valeur > 0 && valeur > (records[nom]?.$1 ?? 0)) records[nom] = (valeur, detail);
  }
}

const recordVictoire = 'Plus large victoire', recordDefaite = 'Plus large défaite', recordButs = 'Buts en un match',
    recordArrets = 'Arrêts en un match', recordSerie = 'Matchs sans défaite', recordSaison = 'Buts en une saison';

// Une partie d'avant la version 20 : on repart des statistiques de carrière des joueurs présents.
void amorcerMemoire(Monde m) {
  final c = m.monClub;
  for (final j in c.effectif ?? <Joueur>[]) {
    if (j.carriereMatchs > 0) {
      c.memoire.joueurs[j.id] = Ancien(j.complet, j.poste, m.saison, m.saison, j.carriereMatchs, j.carriereButs, j.arrets);
    }
  }
}

void memoriserMatch(Monde m, Match match) {
  final c = m.monClub, eff = c.effectif;
  if (eff == null) return;
  final miens = eff.toSet();
  final a = match.a.feuille.any(miens.contains);
  if (!a && !match.b.feuille.any(miens.contains)) return;
  final camp = a ? match.a : match.b, adv = a ? match.b : match.a;
  final mem = c.memoire;
  final pour = a ? match.scoreA : match.scoreB, contre = a ? match.scoreB : match.scoreA;
  final detail = '$pour - $contre contre ${adv.nom} (${m.saison}-${m.saison + 1})';
  mem.record(recordVictoire, pour - contre, detail);
  mem.record(recordDefaite, contre - pour, detail);
  mem.serie = pour >= contre ? mem.serie + 1 : 0;
  mem.record(recordSerie, mem.serie, 'saison ${m.saison}-${m.saison + 1}');
  for (final j in camp.feuille.where(miens.contains)) {
    final s = match.stats[j]!;
    if (!s.aJoue) continue;
    final x = mem.joueurs.putIfAbsent(j.id, () => Ancien(j.complet, j.poste, m.saison, m.saison));
    x
      ..fin = m.saison
      ..matchs += 1
      ..buts += s.buts
      ..arrets += s.arrets;
    mem.record(recordButs, s.buts, '${j.complet} contre ${adv.nom} (${m.saison}-${m.saison + 1})');
    if (j.poste == Poste.gb) mem.record(recordArrets, s.arrets, '${j.complet} contre ${adv.nom} (${m.saison}-${m.saison + 1})');
  }
}

// En fin de saison, avant les montées et la remise à zéro des statistiques.
void memoriserSaison(Monde m) {
  final c = m.monClub;
  final cl = m.classement(m.pouleDe(m.monEquipe));
  final rang = cl.indexWhere((l) => l.equipe == m.monEquipe);
  if (rang < 0) return;
  final l = cl[rang];
  final eff = [...m.effectifDe(m.moi)]..sort((a, b) => b.buts.compareTo(a.buts));
  final but = eff.firstOrNull;
  if (but != null) c.memoire.record(recordSaison, but.buts, '${but.complet} (${m.saison}-${m.saison + 1})');
  c.memoire.saisons.add('${m.saison}-${m.saison + 1} : ${rang == 0 ? '1er' : '${rang + 1}e'} de ${m.divisionDe(m.monEquipe).nom}, '
      '${l.g} V ${l.n} N ${l.p} D${but == null || but.buts == 0 ? '' : ', meilleur buteur ${but.complet} (${but.buts})'}');
  // On garde les plus marquants : la sauvegarde reste légère.
  final presents = {for (final j in eff) j.id};
  final partis = c.memoire.joueurs.entries.where((e) => !presents.contains(e.key)).toList()
    ..sort((a, b) => b.value.matchs.compareTo(a.value.matchs));
  for (final e in partis.skip(150)) {
    c.memoire.joueurs.remove(e.key);
  }
}
