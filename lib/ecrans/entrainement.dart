// L'entraînement, en deux pages : la semaine collective, et les programmes individuels (une ligne
// par joueur). Les choix s'ouvrent dans une fenêtre, rangés par famille.
import 'dart:math';
import 'package:flutter/material.dart';
import '../etat.dart';
import '../modele/club.dart';
import '../modele/joueur.dart';
import '../modele/monde.dart';
import '../modele/vie.dart';
import '../theme.dart';
import 'commun.dart';
import 'liens.dart';
import 'tableau.dart';

const _petit = TextStyle(fontSize: 12, color: Colors.white60);

const _familles = <String, (IconData, List<Seance>)>{
  'Physique': (Icons.directions_run, [Seance.physique, Seance.endurance, Seance.musculation, Seance.vitesse]),
  'Attaque': (Icons.sports_handball, [Seance.tir, Seance.technique, Seance.gestes, Seance.automatismesAtt, Seance.contreAttaque, Seance.septMetres]),
  'Défense et gardiens': (Icons.shield, [Seance.defense, Seance.duels, Seance.automatismesDef, Seance.gardiens]),
  'Collectif et mental': (Icons.groups, [Seance.equilibre, Seance.opposition, Seance.tactique, Seance.video]),
  'Souffler': (Icons.local_cafe, [Seance.recuperation, Seance.cohesion]),
};

const _famillesProgrammes = <String, List<Programme>>{
  'Physique': [Programme.explosivite, Programme.cardio, Programme.musculation],
  'Attaque': [Programme.tirLoin, Programme.finition, Programme.meneur],
  'Défense': [Programme.defenseur, Programme.recuperateur],
  'Gardien': [Programme.gardienReflexes, Programme.gardienRelance],
  'Mental (peut changer son tempérament)': [Programme.mental, Programme.leader],
  'Charge de travail': [Programme.doubleSeance, Programme.prevention, Programme.allege],
};

IconData _icone(Seance s) => _familles.values.firstWhere((f) => f.$2.contains(s)).$1;

String _detail(Seance s) => [
      if (attrsTheme[s]!.isNotEmpty) attrsTheme[s]!.map((a) => nomAttr[a]!.toLowerCase()).join(', '),
      if (effetSeance[s] != null) effetSeance[s]!,
    ].join('. ');

Widget _famille(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 2),
      child: Text(t.toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.lightBlueAccent)),
    );

class Entrainement extends StatefulWidget {
  const Entrainement({super.key});
  @override
  State<Entrainement> createState() => _EntrainementState();
}

class _EntrainementState extends State<Entrainement> {
  bool individuel = false;
  int groupe = 0; // 0 tous, 1 gardiens, 2 ailiers, 3 arrières et demis, 4 pivots et défenseurs
  Monde get m => Jeu.monde!;
  Club get c => m.monClub;

  void _fait(VoidCallback f) {
    setState(f);
    Jeu.sauver();
  }

  Future<T?> _fenetre<T>(String titre, List<Widget> Function(BuildContext) enfants) => showDialog<T>(
        context: context,
        builder: (ctx) => SimpleDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          titlePadding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          title: Text(titre, style: Theme.of(ctx).textTheme.titleLarge),
          children: enfants(ctx),
        ),
      );

  Widget _option(BuildContext ctx, Object valeur, String nom, String aide, bool actuel) => SimpleDialogOption(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
        onPressed: () => Navigator.pop(ctx, valeur),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$nom${actuel ? ' ✔' : ''}', style: TextStyle(fontWeight: FontWeight.bold, color: actuel ? Colors.amber : null)),
          if (aide.isNotEmpty) Text(aide, style: _petit),
        ]),
      );

  Future<void> _choisirSeance(List<Seance> semaine, int i) async {
    final s = await _fenetre<Object>('Séance ${i + 1}', (ctx) => [
          for (final f in _familles.entries) ...[
            _famille(f.key),
            for (final x in f.value.$2) _option(ctx, x, nomTheme[x]!, _detail(x), x == semaine[i]),
          ],
        ]);
    if (s is Seance) _fait(() => c.seances = [...semaine]..[i] = s);
  }

  Future<void> _choisirProgramme(Joueur j) async {
    final prog = c.programmes[j.id], seul = c.travailIndiv[j.id], conseil = programmeConseille(j);
    final v = await _fenetre<Object>(j.complet, (ctx) => [
          _option(ctx, 'aucun', 'Aucun programme', '', prog == null && seul == null),
          _option(ctx, conseil, 'Conseillé : ${infoProgramme[conseil]!.$1}', '', false),
          for (final f in _famillesProgrammes.entries)
            if (f.value.any((p) => programmePossible(p, j))) ...[
              _famille(f.key),
              for (final p in f.value.where((p) => programmePossible(p, j)))
                _option(ctx, p, infoProgramme[p]!.$1,
                    infoProgramme[p]!.$3.isNotEmpty ? infoProgramme[p]!.$3 : infoProgramme[p]!.$2.map((a) => '${nomAttr[a]!.toLowerCase()} ${j.v(a)}').join(', '), p == prog),
            ],
          _famille('Une seule qualité, à fond'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(spacing: 6, runSpacing: 4, children: [
              for (final a in Attr.values)
                if (j.poste == Poste.gb || !attrsGardien.contains(a))
                  ChoiceChip(label: Text('${nomAttr[a]} ${j.v(a)}', style: const TextStyle(fontSize: 12)), selected: a == seul, onSelected: (_) => Navigator.pop(ctx, a)),
            ]),
          ),
        ]);
    if (v == null) return;
    _fait(() {
      c.travailIndiv.remove(j.id);
      c.programmes.remove(j.id);
      if (v is Attr) c.travailIndiv[j.id] = v;
      if (v is Programme) c.programmes[j.id] = v;
    });
  }

  @override
  Widget build(BuildContext context) => ListView(children: [
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, icon: Icon(Icons.groups), label: Text('Collectif')),
            ButtonSegment(value: true, icon: Icon(Icons.person), label: Text('Individuel')),
          ],
          selected: {individuel},
          onSelectionChanged: (s) => setState(() => individuel = s.first),
        ),
        const SizedBox(height: 6),
        ...individuel ? _individuel() : _collectif(),
      ]);

  List<Widget> _collectif() {
    final n = nbSeances(m.niveauClub(m.moi));
    final semaine = [for (var i = 0; i < n; i++) i < c.seances.length ? c.seances[i] : c.theme];
    return [
      carte([
        titre(context, 'Ta semaine : ${pluriel(n, 'séance')}'),
        for (var i = 0; i < n; i++)
          Material(
            color: i.isEven ? ligneA : ligneB,
            child: ListTile(
              dense: true,
              leading: Icon(_icone(semaine[i]), color: Colors.amber),
              title: Text('${i + 1}. ${nomTheme[semaine[i]]!}', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(_detail(semaine[i]), style: _petit),
              trailing: const Icon(Icons.edit, size: 18),
              onTap: () => _choisirSeance(semaine, i),
            ),
          ),
        const SizedBox(height: 6),
        const Text('Touche une séance pour la changer. Une semaine variée fait mieux progresser.', style: _petit),
        const SizedBox(height: 8),
        const Text('Ou prends une semaine toute prête :', style: TextStyle(fontWeight: FontWeight.bold)),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final e in semainesTypes.entries)
            OutlinedButton(onPressed: () => _fait(() => c.seances = e.value.take(n).toList()), child: Text(e.key)),
        ]),
      ]),
      carte([
        titre(context, 'Intensité'),
        SegmentedButton<Intensite>(
          showSelectedIcon: false,
          segments: [for (final i in Intensite.values) ButtonSegment(value: i, label: Text(nomIntensite[i]!))],
          selected: {c.intensite},
          onSelectionChanged: (s) => _fait(() => c.intensite = s.first),
        ),
        const Text('Plus c\'est intense, plus on progresse… mais plus on se fatigue et on se blesse.', style: _petit),
        Text('Ton staff : ${c.staff.isEmpty ? 'personne, tu fais tout toi-même' : c.staff.map((s) => '${nomRole[s.role]} (${texteEtoiles(etoilesStaff(s.competence))})').join(', ')}.',
            style: _petit),
      ]),
    ];
  }

  List<Widget> _individuel() {
    const groupes = ['Tous', 'Gardiens', 'Ailiers', 'Arrières', 'Pivots, déf.'];
    int g(Poste p) => switch (p) { Poste.gb => 1, Poste.aig || Poste.aid => 2, Poste.piv || Poste.def => 4, _ => 3 };
    final eff = m.effectifDe(m.moi).where((j) => groupe == 0 || g(j.poste) == groupe).toList()
      ..sort((a, b) => a.poste != b.poste ? a.poste.index - b.poste.index : b.note.compareTo(a.note));
    return [
      carte([
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final (i, t) in groupes.indexed) ChoiceChip(label: Text(t), selected: groupe == i, onSelected: (_) => setState(() => groupe = i)),
        ]),
        const SizedBox(height: 4),
        Wrap(spacing: 6, children: [
          OutlinedButton(
            onPressed: () => _fait(() {
              for (final j in m.effectifDe(m.moi)) {
                c.travailIndiv.remove(j.id);
                c.programmes[j.id] = programmeConseille(j);
              }
            }),
            child: const Text('Programmes conseillés pour tous'),
          ),
          TextButton(
            onPressed: () => _fait(() {
              c.travailIndiv.clear();
              c.programmes.clear();
            }),
            child: const Text('Tout effacer'),
          ),
        ]),
        const Text('Touche une ligne pour choisir le programme, le nom pour ouvrir la fiche.', style: _petit),
        for (final (i, j) in eff.indexed) _ligne(i, j),
        const SizedBox(height: 4),
        const Text(legendeFleches, style: _petit),
      ]),
    ];
  }

  Widget _ligne(int i, Joueur j) {
    final prog = c.programmes[j.id], seul = c.travailIndiv[j.id];
    final progres = progresParSemaine(c, j);
    final vises = [if (seul != null) seul, ...?infoProgramme[prog]?.$2].where(progres.containsKey).toList();
    final l = vises.isEmpty ? progres.keys.toList() : vises;
    final net = l.fold(0.0, (s, a) => s + progres[a]!.$1 - progres[a]!.$2) / max(1, l.length);
    final gain = Attr.values.fold(0, (s, a) => s + j.gain(a));
    return Material(
      color: i.isEven ? ligneA : ligneB,
      child: InkWell(
        onTap: () => _choisirProgramme(j),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            SizedBox(width: 42, child: etiquettePoste(j.poste)),
            const SizedBox(width: 4),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Lien(() => ouvrirJoueur(context, j), Text('${j.court}, ${j.age} ans', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold))),
                Text(prog != null ? infoProgramme[prog]!.$1 : seul != null ? 'Seulement : ${nomAttr[seul]!.toLowerCase()}' : 'Aucun programme',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: prog == null && seul == null ? Colors.white38 : Colors.amber)),
              ]),
            ),
            fleches(net),
            SizedBox(width: 34, child: Center(child: gainSaison(gain))),
            SizedBox(width: 42, child: texteCellule('${j.forme}%', couleur: couleurPourcent(j.forme))),
            const Icon(Icons.edit, size: 16, color: Colors.white54),
            const SizedBox(width: 4),
          ]),
        ),
      ),
    );
  }
}
