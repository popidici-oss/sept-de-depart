// Réglages d'attaque (combinaisons) et des exclusions : onglet Tactique, mi-temps et temps morts.
import 'package:flutter/material.dart';
import '../moteur.dart';

const _petit = TextStyle(fontSize: 12, color: Colors.white60);

Widget _liste<T>(String label, T v, Map<T, String> noms, ValueChanged<T> f) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        DropdownButton<T>(
          value: v,
          isExpanded: true,
          items: [for (final e in noms.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
          onChanged: (x) => f(x as T),
        ),
      ],
    );

class ReglageExclusions extends StatelessWidget {
  final Tactique t;
  final VoidCallback maj;
  const ReglageExclusions(this.t, this.maj, {super.key});

  @override
  Widget build(BuildContext context) {
    final noms = <Combinaison?, String>{null: 'Comme d\'habitude', for (final e in infoCombinaison.entries) e.key: e.value.$1};
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _liste('Un joueur exclu : on joue sans…', t.posteVide, nomPosteVide, (x) {
        t.posteVide = x;
        maj();
      }),
      const Text('Un remplaçant prend le poste de l\'exclu, et le poste choisi ici reste vide. Pour attaquer à 6 quand même, '
          'sors le gardien (réglage « 7 contre 6 », en infériorité).', style: _petit),
      const SizedBox(height: 6),
      _liste('Défense à 5', t.defense5, nomDefense5, (x) {
        t.defense5 = x;
        maj();
      }),
      _liste('Attaque en infériorité', t.enInferiorite, noms, (x) {
        t.enInferiorite = x;
        maj();
      }),
      _liste('Attaque en supériorité (adversaire exclu)', t.enSuperiorite, noms, (x) {
        t.enSuperiorite = x;
        maj();
      }),
      Material(
        type: MaterialType.transparency,
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Arrêter le match à chaque exclusion dans mon équipe'),
          subtitle: const Text('L\'écran Équipe s\'ouvre pour que tu décides.', style: _petit),
          value: t.pauseExclusion,
          onChanged: (v) {
            t.pauseExclusion = v;
            maj();
          },
        ),
      ),
    ]);
  }
}

class ReglageCombinaisons extends StatelessWidget {
  final Tactique t;
  final VoidCallback maj;
  final Map<Combinaison, (int, int)> bilan; // pendant un match : essais et buts
  const ReglageCombinaisons(this.t, this.maj, {super.key, this.bilan = const {}});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text('Laisser le staff choisir les combinaisons'),
            subtitle: const Text('Trop répétée, une combinaison est lue par la défense.', style: _petit),
            value: t.combinaisons.isEmpty,
            onChanged: (v) {
              t.combinaisons = v ? {} : {for (final c in Combinaison.values) c: c == Combinaison.libre ? 3 : c == Combinaison.kempa ? 0 : 1};
              maj();
            },
          ),
        ),
        for (final c in Combinaison.values)
          if (t.combinaisons.isNotEmpty || bilan.containsKey(c))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${infoCombinaison[c]!.$1}${bilan[c] == null ? '' : ' : ${bilan[c]!.$2} but${bilan[c]!.$2 > 1 ? 's' : ''} sur ${bilan[c]!.$1}'}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(infoCombinaison[c]!.$2, style: _petit),
                if (t.combinaisons.isNotEmpty)
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(visualDensity: VisualDensity.compact),
                    segments: const [
                      ButtonSegment(value: 0, label: Text('Jamais')),
                      ButtonSegment(value: 1, label: Text('Parfois')),
                      ButtonSegment(value: 3, label: Text('Souvent')),
                    ],
                    selected: {t.combinaisons[c] ?? 0},
                    onSelectionChanged: (s) {
                      t.combinaisons[c] = s.first;
                      maj();
                    },
                  ),
              ]),
            ),
      ]);
}

// Pendant le jeu : la combinaison à jouer à la prochaine attaque placée.
Future<void> annoncerCombinaison(BuildContext context, Camp c) async {
  final x = await showDialog<Combinaison>(
    context: context,
    builder: (ctx) => SimpleDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      title: Text('Prochaine attaque', style: Theme.of(ctx).textTheme.titleLarge),
      children: [
        for (final k in Combinaison.values)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, k),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(infoCombinaison[k]!.$1, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
              Text(infoCombinaison[k]!.$2, style: const TextStyle(fontSize: 13)),
            ]),
          ),
      ],
    ),
  );
  if (x != null) c.annoncee = x;
}
