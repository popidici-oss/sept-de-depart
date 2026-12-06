// Le championnat : 12 clubs, matchs aller et retour (22 journées), classement et sauvegarde.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'moteur.dart';

// Les 12 clubs (tous inventés) : nom, couleur, niveau (9 = faible, 15 = très fort).
const clubs = [
  ('HBC Vallée Bleue', 0xFF1E88E5, 12),
  ('US Rochebrune', 0xFFE53935, 13),
  ('Olympique Val-d\'Argent', 0xFF455A64, 15),
  ('Hand Club des Tilleuls', 0xFFFDD835, 10),
  ('Entente Bois-Joli', 0xFFFB8C00, 11),
  ('Stade des Hauts-Prés', 0xFF8E24AA, 14),
  ('AS Belle-Rive', 0xFF00ACC1, 9),
  ('Cercle du Haut-Marais', 0xFF880E4F, 12),
  ('Racing Côte-Sauvage', 0xFF283593, 13),
  ('Union des Grands-Chênes', 0xFF6D4C41, 10),
  ('Étoile du Mont-Ardent', 0xFFEC407A, 14),
  ('Sporting Lac-Doré', 0xFFECEFF1, 11),
];

class Rencontre {
  final int dom, ext;
  int? butsDom, butsExt;
  Rencontre(this.dom, this.ext, [this.butsDom, this.butsExt]);
  bool get jouee => butsDom != null;
  bool concerne(int e) => dom == e || ext == e;
}

class Ligne {
  final int equipe;
  int j = 0, g = 0, n = 0, p = 0, bp = 0, bc = 0;
  Ligne(this.equipe);
  int get pts => 2 * g + n; // handball : victoire 2 points, nul 1 point
  int get diff => bp - bc;
}

class Saison {
  final List<Equipe> equipes;
  final int moi;
  int annee;
  List<List<Rencontre>> calendrier;
  int journee; // prochaine journée à jouer (0 à 21) ; 22 = saison finie

  Saison(this.equipes, this.moi, this.annee, this.calendrier, this.journee);

  static List<Equipe> creerClubs(Random r) {
    final pris = <String>{};
    return [
      for (final (nom, couleur, niveau) in clubs)
        genererEquipe(r, nom, couleur, Systeme.values[r.nextInt(3)],
            niveau: niveau, nomsPris: pris)
    ];
  }

  factory Saison.nouvelle(List<Equipe> equipes, int moi, Random r) =>
      Saison(equipes, moi, 1, _calendrier(equipes.length, r), 0);

  // Méthode « du cercle » : chaque club rencontre tous les autres, puis matchs retour.
  static List<List<Rencontre>> _calendrier(int n, Random r) {
    final ordre = List.generate(n, (i) => i)..shuffle(r);
    final aller = <List<Rencontre>>[];
    for (var tour = 0; tour < n - 1; tour++) {
      final j = <Rencontre>[];
      for (var i = 0; i < n ~/ 2; i++) {
        final x = ordre[i], y = ordre[n - 1 - i];
        j.add((tour + i).isEven ? Rencontre(x, y) : Rencontre(y, x));
      }
      aller.add(j);
      ordre.insert(1, ordre.removeLast());
    }
    final retour = [
      for (final j in aller) [for (final m in j) Rencontre(m.ext, m.dom)]
    ];
    return [...aller, ...retour];
  }

  Equipe get monEquipe => equipes[moi];
  bool get finie => journee >= calendrier.length;
  Rencontre? get monMatch =>
      finie ? null : calendrier[journee].firstWhere((m) => m.concerne(moi));

  List<Ligne> classement() {
    final l = [for (var i = 0; i < equipes.length; i++) Ligne(i)];
    for (final j in calendrier) {
      for (final m in j.where((m) => m.jouee)) {
        final d = l[m.dom], e = l[m.ext];
        d.j++;
        e.j++;
        d.bp += m.butsDom!;
        d.bc += m.butsExt!;
        e.bp += m.butsExt!;
        e.bc += m.butsDom!;
        if (m.butsDom! > m.butsExt!) {
          d.g++;
          e.p++;
        } else if (m.butsDom! < m.butsExt!) {
          e.g++;
          d.p++;
        } else {
          d.n++;
          e.n++;
        }
      }
    }
    l.sort((a, b) => b.pts != a.pts
        ? b.pts.compareTo(a.pts)
        : b.diff != a.diff
            ? b.diff.compareTo(a.diff)
            : b.bp.compareTo(a.bp));
    return l;
  }

  int rang(int e) => classement().indexWhere((l) => l.equipe == e) + 1;

  // Les 5 derniers résultats d'un club : V, N ou D.
  List<String> forme(int e) {
    final res = <String>[];
    for (final j in calendrier.take(journee)) {
      for (final m in j.where((m) => m.jouee && m.concerne(e))) {
        final pour = m.dom == e ? m.butsDom! : m.butsExt!;
        final contre = m.dom == e ? m.butsExt! : m.butsDom!;
        res.add(pour > contre ? 'V' : (pour == contre ? 'N' : 'D'));
      }
    }
    return res.length > 5 ? res.sublist(res.length - 5) : res;
  }

  Match preparerMonMatch(Random r) {
    final m = monMatch!;
    for (final e in equipes) {
      if (e != monEquipe) e.compositionAuto();
    }
    return Match(equipes[m.dom], equipes[m.ext], r);
  }

  // Enregistre mon match (déjà joué), calcule les autres matchs de la journée,
  // met à jour la forme des joueurs, puis passe à la journée suivante.
  List<Rencontre> terminerJournee(Match monMatchJoue, Random r) {
    final journeeJouee = calendrier[journee];
    final matchs = <Match>[];
    for (final m in journeeJouee) {
      Match match;
      if (m.concerne(moi)) {
        match = monMatchJoue;
      } else {
        match = Match(equipes[m.dom], equipes[m.ext], r)..simuler();
      }
      m.butsDom = match.scoreA;
      m.butsExt = match.scoreB;
      matchs.add(match);
    }
    for (final match in matchs) {
      for (final e in [match.a, match.b]) {
        for (final j in e.effectif) {
          if (e.titulaires.contains(j)) {
            final s = match.stats[j]!;
            j.matchsSaison++;
            j.butsSaison += s.buts;
            j.arretsSaison += s.arrets;
            j.forme = max(25, j.forme - 7 - r.nextInt(4));
          } else {
            j.forme = min(100, j.forme + 12);
          }
        }
      }
    }
    journee++;
    enregistrer();
    return journeeJouee;
  }

  void nouvelleSaison(Random r) {
    annee++;
    journee = 0;
    calendrier = _calendrier(equipes.length, r);
    for (final e in equipes) {
      for (final j in e.effectif) {
        j.forme = 100;
        j.matchsSaison = 0;
        j.butsSaison = 0;
        j.arretsSaison = 0;
      }
      e.compositionAuto();
    }
    enregistrer();
  }

  List<(Joueur, Equipe)> buteurs() {
    final l = [
      for (final e in equipes)
        for (final j in e.effectif)
          if (j.butsSaison > 0) (j, e)
    ];
    l.sort((a, b) => b.$1.butsSaison.compareTo(a.$1.butsSaison));
    return l;
  }

  // ------------------------------------------------------------------ sauvegarde

  static File get fichier {
    final essai = Platform.environment['SEPT_SAUVEGARDE'];
    if (essai != null) return File(essai);
    final base = Platform.isWindows
        ? Platform.environment['APPDATA'] ?? '.'
        : '${Platform.environment['HOME']}/.local/share';
    return File('$base/sept-de-depart/sauvegarde.json');
  }

  void enregistrer() {
    final f = fichier;
    f.parent.createSync(recursive: true);
    final tmp = File('${f.path}.tmp');
    tmp.writeAsStringSync(jsonEncode({
      'version': 1,
      'moi': moi,
      'annee': annee,
      'journee': journee,
      'equipes': [for (final e in equipes) e.versJson()],
      'calendrier': [
        for (final j in calendrier)
          [for (final m in j) [m.dom, m.ext, m.butsDom, m.butsExt]]
      ],
    }));
    tmp.renameSync(f.path);
  }

  static Saison? charger() {
    try {
      final d = jsonDecode(fichier.readAsStringSync());
      return Saison(
        [for (final e in d['equipes']) Equipe.depuisJson(e)],
        d['moi'],
        d['annee'],
        [
          for (final j in d['calendrier'])
            [for (final m in j) Rencontre(m[0], m[1], m[2], m[3])]
        ],
        d['journee'],
      );
    } catch (_) {
      return null;
    }
  }
}
