// Jets de 7 m : la liste des tireurs et celle des gardiens, avec le nombre d'échecs permis à chacun.
import 'package:flutter/material.dart';
import '../modele/joueur.dart';
import '../modele/monde.dart';
import '../moteur.dart' show Match;
import '../orientation.dart';
import 'commun.dart';
import 'liens.dart';
import 'stats.dart';

class Reglage7m extends StatelessWidget {
  final Club c;
  final List<Joueur> joueurs;
  final VoidCallback change;
  final Match? match; // match en cours : affiche les échecs du jour
  const Reglage7m(this.c, this.joueurs, this.change, {super.key, this.match});

  Widget _liste(BuildContext context, bool gardien) {
    final liste = gardien ? c.gardiens7 : c.tireurs7;
    final possibles = joueurs.where((j) => (j.poste == Poste.gb) == gardien).toList()
      ..sort((a, b) => gardien ? b.gardienFace.compareTo(a.gardienFace) : b.tir7m.compareTo(a.tir7m));
    Joueur? de(int id) => possibles.where((j) => j.id == id).firstOrNull;
    String qualites(Joueur j) => gardien
        ? 'face-à-face ${j.v(Attr.unContreUnGb)}, réflexes ${j.v(Attr.reflexes)}'
        : '7 m ${j.v(Attr.septMetres)}, sang-froid ${j.v(Attr.sangFroid)}';
    final (un, plusieurs) = gardien ? ('but', 'buts') : ('échec', 'échecs');
    final visibles = [for (final (i, x) in liste.indexed) if (de(x.$1) != null) i];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(gardien ? 'Gardiens' : 'Tireurs', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
      if (visibles.isEmpty)
        Text('Automatique : le staff choisit le meilleur, en le faisant entrer du banc s\'il le faut.',
            style: const TextStyle(fontSize: 12, color: Colors.white60)),
      for (final (rang, i) in visibles.indexed)
        () {
          final j = de(liste[i].$1)!;
          final saison = texte7m(j, j.detail);
          return Row(children: [
            SizedBox(width: 20, child: Text('${rang + 1}.', style: const TextStyle(fontWeight: FontWeight.bold))),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Lien(() => ouvrirJoueur(context, j, consultation: match != null),
                    Text(j.court, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold))),
                Text(
                    '${qualites(j)}${saison == '-' ? '' : ' · saison $saison'}'
                    '${match == null ? '' : ' · ce match : ${match!.echecs7[j] ?? 0} $un${(match!.echecs7[j] ?? 0) > 1 ? 's' : ''}'}',
                    style: const TextStyle(fontSize: 11, color: Colors.white60)),
              ]),
            ),
            DropdownButton<int>(
              value: liste[i].$2,
              items: [
                for (final n in {1, 2, 3, 4, 0, liste[i].$2})
                  DropdownMenuItem(value: n, child: Text(n == 0 ? 'Toujours' : '$n ${n > 1 ? plusieurs : un}')),
              ],
              onChanged: (n) {
                liste[i] = (j.id, n!);
                change();
              },
            ),
            IconButton(
              tooltip: 'Monter dans la liste',
              visualDensity: VisualDensity.compact,
              onPressed: rang == 0
                  ? null
                  : () {
                      final k = visibles[rang - 1];
                      final x = liste[k];
                      liste[k] = liste[i];
                      liste[i] = x;
                      change();
                    },
              icon: const Icon(Icons.arrow_upward, size: 18),
            ),
            IconButton(
              tooltip: 'Retirer de la liste',
              visualDensity: VisualDensity.compact,
              onPressed: () {
                liste.removeAt(i);
                change();
              },
              icon: const Icon(Icons.close, size: 18),
            ),
          ]);
        }(),
      DropdownButton<int>(
        key: ValueKey('ajout7-$gardien'),
        isExpanded: true,
        value: null,
        hint: Text(gardien ? 'Ajouter un gardien…' : 'Ajouter un tireur…'),
        items: [
          for (final j in possibles.where((j) => !liste.any((x) => x.$1 == j.id)))
            DropdownMenuItem(value: j.id, child: Text('${j.court} (${qualites(j)})', maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (id) {
          liste.add((id!, 2));
          change();
        },
      ),
      const SizedBox(height: 6),
    ]);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text(
            'Le temps est arrêté : le tireur et le gardien choisis peuvent entrer du banc juste pour le jet. Le premier de la '
            'liste s\'en charge ; après le nombre d\'échecs indiqué (ou de buts encaissés), on passe au suivant. '
            'Le compte repart à zéro à chaque match.',
            style: TextStyle(fontSize: 12, color: Colors.white60)),
        const SizedBox(height: 6),
        _liste(context, false),
        _liste(context, true),
        Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text('Compter seulement les échecs d\'affilée'),
            subtitle: const Text('Une réussite remet le compte à zéro.', style: TextStyle(fontSize: 12)),
            value: c.suite7,
            onChanged: (v) {
              c.suite7 = v;
              change();
            },
          ),
        ),
      ]);
}

// Le même réglage, ouvert pendant un match.
class Ecran7m extends StatefulWidget {
  final Club c;
  final List<Joueur> feuille;
  final Match m;
  const Ecran7m(this.c, this.feuille, this.m, {super.key});
  @override
  State<Ecran7m> createState() => _Ecran7mState();
}

class _Ecran7mState extends State<Ecran7m> {
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(toolbarHeight: 38, title: const Text('Jets de 7 m'), actions: const [BoutonRotation()]),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(8), children: [
            carte([Reglage7m(widget.c, widget.feuille, () => setState(() {}), match: widget.m)]),
          ]),
        ),
      );
}
