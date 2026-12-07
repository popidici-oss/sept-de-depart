// Statistiques détaillées : les mêmes colonnes pour un match et pour la saison.
import 'package:flutter/material.dart';
import '../moteur.dart';
import '../orientation.dart';
import '../theme.dart';
import 'liens.dart';
import 'tableau.dart';

class LigneStats {
  final Joueur j;
  final StatsDetail d;
  final int matchs, buts; // sur la saison, matchs d'avant les statistiques détaillées compris
  final double note;
  const LigneStats(this.j, this.d, this.matchs, this.buts, this.note);
  LigneStats.saison(this.j)
      : d = j.detail,
        matchs = j.matchs,
        buts = j.buts,
        note = j.noteMoyenne;
  LigneStats.match(this.j, Match m)
      : d = detailDuMatch(m, j),
        matchs = m.stats[j]!.aJoue ? 1 : 0,
        buts = m.stats[j]!.buts,
        note = m.stats[j]!.note(j);
}

String pourcent(int a, int b) => b == 0 ? '-' : '${(100 * a / b).round()}%';
String texte7m(Joueur j, StatsDetail d) {
  final (a, b) = j.poste == Poste.gb ? (d.sept7Arretes, d.sept7Subis) : (d.septBut, d.sept);
  return b == 0 ? '-' : '$a/$b';
}

double _part(int a, int b) => b == 0 ? -1 : a / b;

List<Colonne<LigneStats>> colonnesStats({required bool saison}) {
  Colonne<LigneStats> nb(String t, String aide, int Function(StatsDetail) f, [double l = 34]) => Colonne(t, aide, l, 0, (x) {
        final v = f(x.d);
        return texteCellule('$v', couleur: v == 0 ? Colors.white38 : null);
      }, cle: (x) => f(x.d));
  return [
    Colonne('Poste', 'Poste', 42, 0, (x) => etiquettePoste(x.j.poste), cle: (x) => x.j.poste.index, decroissant: false),
    Colonne('Nom', 'Nom du joueur', 104, 0,
        (x) => Padding(padding: const EdgeInsets.only(left: 4), child: texteCellule(x.j.court, gras: true, align: TextAlign.left)),
        cle: (x) => x.j.nom, decroissant: false, souple: true),
    if (saison) Colonne('M', 'Matchs joués', 28, 0, (x) => texteCellule('${x.matchs}'), cle: (x) => x.matchs),
    Colonne('Min', saison ? 'Minutes par match' : 'Minutes jouées', 32, 0,
        (x) => texteCellule('${(x.d.minutes / (x.d.matchs == 0 ? 1 : x.d.matchs)).round()}'),
        cle: (x) => x.d.minutes / (x.d.matchs == 0 ? 1 : x.d.matchs)),
    Colonne('Note', 'Note de match, sur 10', 38, 0, (x) => celluleMoyenne(x.note, x.note > 0), cle: (x) => x.note),
    Colonne('Éval', 'Évaluation${saison ? ' par match' : ''} : buts, passes décisives, interceptions, contres et arrêts, '
        'moins tirs manqués, pertes de balle et exclusions', 40, 0,
        (x) => texteCellule(x.d.matchs == 0 ? '-' : x.d.evaluation.toStringAsFixed(saison ? 1 : 0), gras: true, couleur: Colors.amber),
        cle: (x) => x.d.evaluation),
    Colonne('Buts', 'Buts', 36, 0, (x) => texteCellule('${x.buts}', gras: x.buts > 0), cle: (x) => x.buts),
    Colonne('Tir%', 'Réussite au tir', 42, 0, (x) => texteCellule(pourcent(x.d.buts, x.d.tirs)), cle: (x) => _part(x.d.buts, x.d.tirs)),
    Colonne('7 m', 'Jets de 7 m réussis / tirés (gardien : arrêtés / cadrés)', 40, 0, (x) => texteCellule(texte7m(x.j, x.d)),
        cle: (x) => x.j.poste == Poste.gb ? x.d.sept7Arretes : x.d.septBut),
    nb('P.D.', 'Passes décisives', (d) => d.passes),
    nb('Pert', 'Pertes de balle', (d) => d.pertes),
    nb('Int', 'Interceptions', (d) => d.interceptions, 30),
    nb('Ctr', 'Tirs contrés', (d) => d.contres, 30),
    nb('Arr', 'Arrêts (gardien)', (d) => d.arrets),
    Colonne('Arr%', 'Arrêts sur tirs cadrés (gardien)', 42, 0, (x) => texteCellule(pourcent(x.d.arrets, x.d.subis)),
        cle: (x) => _part(x.d.arrets, x.d.subis)),
    nb("2'", 'Exclusions de 2 minutes', (d) => d.deux, 26),
  ];
}

// Un tableau large : il défile de gauche à droite si l'écran est trop étroit.
class TableauStats extends StatefulWidget {
  final List<LigneStats> lignes;
  final bool saison;
  final void Function(Joueur)? toucher;
  const TableauStats(this.lignes, {super.key, required this.saison, this.toucher});
  @override
  State<TableauStats> createState() => _TableauStatsState();
}

class _TableauStatsState extends State<TableauStats> {
  final _tri = TriTableau();
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, bc) {
        final colonnes = colonnesStats(saison: widget.saison);
        final mini = colonnes.fold(8.0, (s, c) => s + c.largeur);
        final largeur = bc.maxWidth < mini ? mini : bc.maxWidth;
        final (entete, lignes) = tableau<LigneStats>(
          largeur: largeur,
          colonnes: colonnes,
          lignes: widget.lignes,
          tri: _tri,
          maj: () => setState(() {}),
          toucher: (x) => widget.toucher?.call(x.j),
        );
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: largeur, child: Column(children: [entete, Expanded(child: ListView(children: lignes))])),
        );
      });
}

// Toutes les statistiques d'un match : comparaison des équipes, puis chaque joueur.
class StatsMatch extends StatelessWidget {
  final Match m;
  const StatsMatch(this.m, {super.key});

  @override
  Widget build(BuildContext context) {
    List<LigneStats> lignes(Camp c) =>
        [for (final j in c.feuille) if (m.stats[j]!.minutes > 0) LigneStats.match(j, m)]..sort((a, b) => b.note.compareTo(a.note));
    StatsDetail total(Camp c) => lignes(c).fold(StatsDetail(), (s, x) => s..ajouter(x.d));
    final a = total(m.a), b = total(m.b);
    final faits = [
      ('Buts', '${a.buts}', '${b.buts}'),
      ('Tirs', '${a.tirs}', '${b.tirs}'),
      ('Réussite au tir', pourcent(a.buts, a.tirs), pourcent(b.buts, b.tirs)),
      ('Jets de 7 m', '${a.septBut}/${a.sept}', '${b.septBut}/${b.sept}'),
      ('Passes décisives', '${a.passes}', '${b.passes}'),
      ('Pertes de balle', '${a.pertes}', '${b.pertes}'),
      ('Interceptions', '${a.interceptions}', '${b.interceptions}'),
      ('Tirs contrés', '${a.contres}', '${b.contres}'),
      ('Arrêts du gardien', '${a.arrets} (${pourcent(a.arrets, a.subis)})', '${b.arrets} (${pourcent(b.arrets, b.subis)})'),
      ('Cartons jaunes', '${a.jaunes}', '${b.jaunes}'),
      ('Exclusions 2 min', '${a.deux}', '${b.deux}'),
      ('Cartons rouges', '${a.rouges}', '${b.rouges}'),
    ];
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 38,
          title: const Text('Statistiques du match'),
          actions: const [BoutonRotation()],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(32),
            child: SizedBox(
              height: 32,
              child: TabBar(tabs: [
                const Tab(text: 'Équipes'),
                for (final c in [m.a, m.b]) Tab(child: Text(c.nom, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
            ),
          ),
        ),
        body: SafeArea(
          child: TabBarView(physics: const NeverScrollableScrollPhysics(), children: [
            ListView(children: [
              for (final (i, (t, x, y)) in faits.indexed)
                Container(
                  color: i.isEven ? ligneA : ligneB,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    Expanded(child: texteCellule(x, gras: true)),
                    SizedBox(width: 140, child: texteCellule(t, couleur: Colors.white70)),
                    Expanded(child: texteCellule(y, gras: true)),
                  ]),
                ),
            ]),
            for (final c in [m.a, m.b]) TableauStats(lignes(c), saison: false, toucher: (j) => ouvrirJoueur(context, j, consultation: true)),
          ]),
        ),
      ),
    );
  }
}
