// Deux pages à lire : le bilan de mi-saison et l'histoire du club.
import 'package:flutter/material.dart';
import '../etat.dart';
import '../modele/bilan.dart';
import '../modele/joueur.dart';
import '../modele/memoire.dart';
import '../orientation.dart';
import 'commun.dart';
import 'liens.dart';

Widget _page(BuildContext context, String nom, List<Widget> cartes) => Scaffold(
      appBar: AppBar(toolbarHeight: ecranBas(context) ? 38 : null, title: Text(nom), actions: const [BoutonRotation()]),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(4), children: cartes)),
    );

class EcranBilan extends StatelessWidget {
  const EcranBilan({super.key});
  @override
  Widget build(BuildContext context) => _page(context, 'Bilan de la saison en cours', [
        for (final (t, lignes) in bilanMiSaison(Jeu.monde!))
          carte([
            titre(context, t),
            for (final l in lignes) Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: TexteLie(l)),
          ]),
      ]);
}

class EcranHistoire extends StatelessWidget {
  const EcranHistoire({super.key});
  @override
  Widget build(BuildContext context) {
    final m = Jeu.monde!, c = m.monClub, mem = c.memoire;
    final presents = {for (final j in m.effectifDe(m.moi)) j.id};
    List<MapEntry<int, Ancien>> tri(int Function(Ancien) f) =>
        mem.joueurs.entries.where((e) => f(e.value) > 0).toList()..sort((a, b) => f(b.value).compareTo(f(a.value)));
    Widget ligne(int i, MapEntry<int, Ancien> e, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            SizedBox(width: 24, child: Text('${i + 1}')),
            Expanded(
                child: Text('${e.value.nom} (${abrPoste[e.value.poste]}, ${e.value.periode})',
                    style: TextStyle(color: presents.contains(e.key) ? Colors.amber : null))),
            Text(v, style: const TextStyle(fontWeight: FontWeight.bold)),
          ]),
        );
    Widget classement(String t, int Function(Ancien) f, String unite) {
      final l = tri(f);
      return l.isEmpty
          ? const SizedBox.shrink()
          : carte([titre(context, t), for (final (i, e) in l.take(10).indexed) ligne(i, e, pluriel(f(e.value), unite))]);
    }

    final gloires = tri((a) => a.matchs).where((e) => e.value.gloire && !presents.contains(e.key)).toList();
    return _page(context, 'Histoire du club', [
      carte([
        titre(context, 'Records'),
        if (mem.records.isEmpty) const Text('Les records s\'écriront au fil des matchs.'),
        for (final n in [recordVictoire, recordDefaite, recordSerie, recordButs, recordArrets, recordSaison])
          if (mem.records[n] case (final v, final d))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: TexteLie('$n : ${n == recordVictoire || n == recordDefaite ? '' : '$v, '}$d'),
            ),
      ]),
      classement('Meilleurs buteurs de l\'histoire', (a) => a.buts, 'but'),
      classement('Les plus fidèles', (a) => a.matchs, 'match'),
      classement('Meilleurs gardiens', (a) => a.poste == Poste.gb ? a.arrets : 0, 'arrêt'),
      carte([
        titre(context, 'Anciennes gloires'),
        if (gloires.isEmpty) const Text('Un joueur parti y entre avec 60 matchs, 250 buts ou 500 arrêts au club.'),
        for (final (i, e) in gloires.take(20).indexed)
          ligne(i, e, '${pluriel(e.value.matchs, 'match')}, ${e.value.poste == Poste.gb ? pluriel(e.value.arrets, 'arrêt') : pluriel(e.value.buts, 'but')}'),
      ]),
      if (mem.saisons.isNotEmpty) carte([titre(context, 'Saison par saison'), for (final s in mem.saisons.reversed) TexteLie(s)]),
      if (c.palmares.isNotEmpty) carte([titre(context, 'Palmarès'), for (final p in c.palmares.reversed) TexteLie(p)]),
      const Padding(
        padding: EdgeInsets.all(8),
        child: Text('En jaune : joueurs encore au club. L\'histoire est suivie depuis la version 20.',
            style: TextStyle(fontSize: 12, color: Colors.white60)),
      ),
    ]);
  }
}
