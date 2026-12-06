// Le bureau de l'entraîneur : prochain match, effectif, classement et résultats.
import 'dart:math';
import 'package:flutter/material.dart';
import 'moteur.dart';
import 'saison.dart';
import 'ecran_match.dart';
import 'main.dart' show etoiles;

class Bureau extends StatefulWidget {
  final Saison s;
  const Bureau(this.s, {super.key});
  @override
  State<Bureau> createState() => _BureauState();
}

class _BureauState extends State<Bureau> {
  int onglet = 0;
  final r = Random();
  Saison get s => widget.s;

  @override
  Widget build(BuildContext context) {
    final titre = s.finie
        ? 'Saison ${s.annee} terminée'
        : 'Saison ${s.annee} — journée ${s.journee + 1} sur ${s.calendrier.length}';
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          CircleAvatar(radius: 9, backgroundColor: Color(s.monEquipe.couleur)),
          const SizedBox(width: 10),
          Text(s.monEquipe.nom),
          const SizedBox(width: 16),
          Text(titre, style: const TextStyle(fontSize: 15, color: Colors.white70)),
        ]),
      ),
      body: Row(children: [
        NavigationRail(
          selectedIndex: onglet,
          onDestinationSelected: (i) => setState(() => onglet = i),
          labelType: NavigationRailLabelType.all,
          destinations: const [
            NavigationRailDestination(icon: Icon(Icons.sports_handball), label: Text('Match')),
            NavigationRailDestination(icon: Icon(Icons.groups), label: Text('Effectif')),
            NavigationRailDestination(icon: Icon(Icons.leaderboard), label: Text('Classement')),
            NavigationRailDestination(icon: Icon(Icons.list_alt), label: Text('Résultats')),
          ],
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: switch (onglet) {
              0 => _prochainMatch(),
              1 => _effectif(),
              2 => _classement(),
              _ => _resultats(),
            },
          ),
        ),
      ]),
    );
  }

  // ---------------------------------------------------------------- prochain match

  Widget _club(int i, {bool alignDroite = false}) {
    final e = s.equipes[i];
    final f = s.forme(i);
    return Column(
      crossAxisAlignment: alignDroite ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          CircleAvatar(radius: 12, backgroundColor: Color(e.couleur)),
          const SizedBox(width: 8),
          Text(e.nom,
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: i == s.moi ? Colors.amber : null)),
        ]),
        const SizedBox(height: 6),
        etoiles(e.niveau),
        const SizedBox(height: 6),
        Text(s.journee == 0
            ? 'Début de saison'
            : '${s.rang(i)}${s.rang(i) == 1 ? 'er' : 'e'} au classement'),
        const SizedBox(height: 6),
        Row(mainAxisSize: MainAxisSize.min, children: [
          for (final x in f)
            Container(
              margin: const EdgeInsets.only(right: 3),
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: x == 'V' ? Colors.green : (x == 'N' ? Colors.grey : Colors.red),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(x, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            ),
        ]),
      ],
    );
  }

  Widget _prochainMatch() {
    if (s.finie) return _finDeSaison();
    final rm = s.monMatch!;
    final e = s.monEquipe;
    final fatigues = e.titulaires.where((j) => j.forme < 55).toList();
    return ListView(children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            Text('Journée ${s.journee + 1} — ${rm.dom == s.moi ? 'à domicile' : 'à l\'extérieur'}',
                style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _club(rm.dom)),
              const Text('contre', style: TextStyle(fontSize: 18)),
              Expanded(child: _club(rm.ext, alignDroite: true)),
            ]),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Ta défense', style: TextStyle(fontWeight: FontWeight.bold)),
                DropdownButton<Systeme>(
                  value: e.systeme,
                  isExpanded: true,
                  items: [
                    for (final x in Systeme.values)
                      DropdownMenuItem(value: x, child: Text(nomSysteme[x]!)),
                  ],
                  onChanged: (x) => setState(() {
                    e.systeme = x!;
                    s.enregistrer();
                  }),
                ),
                Text(aideSysteme[e.systeme]!,
                    style: const TextStyle(fontSize: 12, color: Colors.white60)),
                const SizedBox(height: 10),
                Text('Tu pourras la changer à la mi-temps.',
                    style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
              ]),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Ton sept de départ', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                for (final j in e.titulaires)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(children: [
                      SizedBox(width: 40, child: Text(abrPoste[j.poste]!)),
                      Expanded(child: Text('${j.prenom} ${j.nom}')),
                      SizedBox(width: 90, child: BarreForme(j.forme)),
                    ]),
                  ),
                if (fatigues.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                      '⚠ ${pluriel(fatigues.length, 'titulaire')} fatigué${fatigues.length > 1 ? 's' : ''} : '
                      'pense à faire jouer un remplaçant (onglet Effectif).',
                      style: const TextStyle(color: Colors.orangeAccent, fontSize: 13)),
                ],
              ]),
            ),
          ),
        ),
      ]),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        FilledButton.icon(
          onPressed: () => _jouer(true),
          icon: const Icon(Icons.play_arrow),
          label: const Text('Jouer le match'),
          style: FilledButton.styleFrom(padding: const EdgeInsets.all(20)),
        ),
        const SizedBox(width: 16),
        OutlinedButton.icon(
          onPressed: () => _jouer(false),
          icon: const Icon(Icons.fast_forward),
          label: const Text('Résultat direct'),
          style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(20)),
        ),
      ]),
    ]);
  }

  Future<void> _jouer(bool anime) async {
    final rm = s.monMatch!;
    final moi = rm.dom == s.moi ? 0 : 1;
    final m = s.preparerMonMatch(r);
    Match? joue;
    if (anime) {
      joue = await Navigator.push<Match>(
          context, MaterialPageRoute(builder: (_) => EcranMatch(m, moi)));
    } else {
      joue = m..simuler();
    }
    if (joue == null || !mounted) return;
    final numero = s.journee + 1;
    final res = s.terminerJournee(joue, r);
    setState(() {});
    final rang = s.rang(s.moi);
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Résultats de la journée $numero'),
        content: SizedBox(
          width: 520,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final x in res) _ligneResultat(x),
            const SizedBox(height: 14),
            Text('Ton club est $rang${rang == 1 ? 'er' : 'e'} au classement.',
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ]),
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
      ),
    );
  }

  Widget _ligneResultat(Rencontre x) {
    final moi = x.concerne(s.moi);
    final st = TextStyle(
        fontWeight: moi ? FontWeight.bold : null, color: moi ? Colors.amber : null);
    final d = x.butsDom!, e = x.butsExt!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Expanded(
            child: Text(s.equipes[x.dom].nom,
                textAlign: TextAlign.right,
                style: st.copyWith(decoration: d > e ? TextDecoration.underline : null))),
        SizedBox(
            width: 80,
            child: Text('$d - $e', textAlign: TextAlign.center, style: st)),
        Expanded(
            child: Text(s.equipes[x.ext].nom,
                style: st.copyWith(decoration: e > d ? TextDecoration.underline : null))),
      ]),
    );
  }

  Widget _finDeSaison() {
    final c = s.classement();
    final champion = s.equipes[c.first.equipe];
    final rang = s.rang(s.moi);
    final b = s.buteurs();
    return Center(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.emoji_events, size: 70, color: Colors.amber),
            Text(champion == s.monEquipe ? 'Champion ! Bravo !' : 'Champion : ${champion.nom}',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 10),
            Text('Ton club termine $rang${rang == 1 ? 'er' : 'e'} sur ${s.equipes.length}.'),
            if (b.isNotEmpty)
              Text('Meilleur buteur : ${b.first.$1.prenom} ${b.first.$1.nom} '
                  '(${b.first.$2.nom}), ${b.first.$1.butsSaison} buts'),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => setState(() => s.nouvelleSaison(r)),
              icon: const Icon(Icons.arrow_forward),
              label: Text('Commencer la saison ${s.annee + 1}'),
            ),
          ]),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- effectif

  Widget _effectif() {
    final e = s.monEquipe;
    Widget cel(String t, {double l = 46, bool gras = false, Color? couleur}) => SizedBox(
        width: l,
        child: Text(t,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontWeight: gras ? FontWeight.bold : null,
                color: couleur,
                fontFeatures: const [FontFeature.tabularFigures()])));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Expanded(
          child: Text('Clique sur un joueur pour le mettre titulaire à son poste. '
              'Un joueur qui enchaîne les matchs se fatigue ; au repos, il récupère.'),
        ),
        const SizedBox(width: 12),
        OutlinedButton.icon(
          onPressed: () => setState(() {
            e.compositionAuto();
            s.enregistrer();
          }),
          icon: const Icon(Icons.auto_fix_high),
          label: const Text('Composition automatique'),
        ),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        const SizedBox(width: 84),
        const Expanded(child: Text('Joueur', style: TextStyle(fontWeight: FontWeight.bold))),
        cel('Âge', gras: true),
        cel('Note', gras: true),
        cel('Tir', gras: true),
        cel('Passe', gras: true),
        cel('Vit.', gras: true),
        cel('Déf.', gras: true),
        cel('Gard.', gras: true),
        const SizedBox(width: 110, child: Text('Forme', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold))),
        cel('Matchs', l: 60, gras: true),
        cel('Buts', l: 60, gras: true),
      ]),
      const Divider(),
      Expanded(
        child: ListView(children: [
          for (final p in ordrePostes) ...[
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 2),
              child: Text(nomPoste[p]!, style: const TextStyle(color: Colors.amber)),
            ),
            for (final j in e.duPoste(p))
              InkWell(
                onTap: () => setState(() {
                  e.choisirTitulaire(j);
                  s.enregistrer();
                }),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  color: e.titulaires.contains(j) ? Colors.white10 : null,
                  child: Row(children: [
                    SizedBox(
                      width: 46,
                      child: e.titulaires.contains(j)
                          ? const Tooltip(
                              message: 'Titulaire',
                              child: Icon(Icons.check_circle, color: Colors.greenAccent, size: 20))
                          : const Icon(Icons.event_seat, color: Colors.white30, size: 18),
                    ),
                    CircleAvatar(
                      radius: 13,
                      backgroundColor: Color(e.couleur),
                      child: Text('${j.numero}',
                          style: TextStyle(
                              fontSize: 11,
                              color: Color(e.couleur).computeLuminance() > 0.45
                                  ? Colors.black
                                  : Colors.white)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text('${j.prenom} ${j.nom}')),
                    cel('${j.age}'),
                    cel('${j.note}', gras: true),
                    if (j.poste == Poste.gb) ...[
                      cel('–'), cel('–'), cel('–'), cel('–'), cel('${j.gardien}'),
                    ] else ...[
                      cel('${j.tir}'), cel('${j.passe}'), cel('${j.vitesse}'),
                      cel('${j.defense}'), cel('–'),
                    ],
                    SizedBox(width: 110, child: BarreForme(j.forme)),
                    cel('${j.matchsSaison}', l: 60),
                    cel(j.poste == Poste.gb ? '${j.arretsSaison} arr.' : '${j.butsSaison}', l: 60),
                  ]),
                ),
              ),
          ],
        ]),
      ),
    ]);
  }

  // ---------------------------------------------------------------- classement

  Widget _classement() {
    final c = s.classement();
    const gras = TextStyle(fontWeight: FontWeight.bold);
    Widget cel(String t, {double l = 44, TextStyle? st}) =>
        SizedBox(width: l, child: Text(t, textAlign: TextAlign.center, style: st));
    final b = s.buteurs().take(12).toList();
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        flex: 3,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Row(children: [
                cel('', l: 34),
                const Expanded(child: Text('Club', style: gras)),
                cel('J', st: gras), cel('G', st: gras), cel('N', st: gras), cel('P', st: gras),
                cel('Pour', st: gras), cel('Contre', l: 54, st: gras), cel('Diff.', st: gras),
                cel('Pts', st: gras),
              ]),
              const Divider(),
              for (var i = 0; i < c.length; i++)
                Container(
                  color: c[i].equipe == s.moi ? Colors.amber.withValues(alpha: 0.15) : null,
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(children: [
                    cel('${i + 1}', l: 34),
                    CircleAvatar(radius: 6, backgroundColor: Color(s.equipes[c[i].equipe].couleur)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(s.equipes[c[i].equipe].nom, overflow: TextOverflow.ellipsis)),
                    cel('${c[i].j}'), cel('${c[i].g}'), cel('${c[i].n}'), cel('${c[i].p}'),
                    cel('${c[i].bp}'), cel('${c[i].bc}', l: 54),
                    cel('${c[i].diff > 0 ? '+' : ''}${c[i].diff}'),
                    cel('${c[i].pts}', st: gras),
                  ]),
                ),
              const SizedBox(height: 8),
              const Text('Victoire : 2 points, nul : 1 point.',
                  style: TextStyle(fontSize: 12, color: Colors.white54)),
            ]),
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        flex: 2,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Meilleurs buteurs', style: gras),
              const Divider(),
              if (b.isEmpty) const Text('Aucun match joué pour l\'instant.'),
              for (var i = 0; i < b.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    SizedBox(width: 26, child: Text('${i + 1}.')),
                    CircleAvatar(radius: 5, backgroundColor: Color(b[i].$2.couleur)),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text('${b[i].$1.court} (${abrPoste[b[i].$1.poste]})',
                            style: TextStyle(color: b[i].$2 == s.monEquipe ? Colors.amber : null),
                            overflow: TextOverflow.ellipsis)),
                    Text('${b[i].$1.butsSaison}', style: gras),
                  ]),
                ),
            ]),
          ),
        ),
      ),
    ]);
  }

  // ---------------------------------------------------------------- résultats

  Widget _resultats() {
    if (s.journee == 0) return const Center(child: Text('Aucun match joué pour l\'instant.'));
    return ListView(children: [
      for (var j = s.journee - 1; j >= 0; j--)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Text('Journée ${j + 1}', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              for (final x in s.calendrier[j]) _ligneResultat(x),
            ]),
          ),
        ),
    ]);
  }
}

class BarreForme extends StatelessWidget {
  final int forme;
  const BarreForme(this.forme, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = forme >= 75
        ? Colors.greenAccent
        : forme >= 55
            ? Colors.yellowAccent
            : Colors.deepOrangeAccent;
    return Tooltip(
      message: 'Forme : $forme %',
      child: Row(children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
                value: forme / 100, color: c, backgroundColor: Colors.white12, minHeight: 7),
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(width: 34, child: Text('$forme%', style: const TextStyle(fontSize: 11))),
      ]),
    );
  }
}
