// L'équipe pendant le match : les joueurs sur le terrain et le banc, avec leurs statistiques et
// leur forme du moment. On touche un joueur puis un autre pour les échanger.
import 'package:flutter/material.dart';
import '../moteur.dart';
import '../orientation.dart';
import '../theme.dart';
import 'commun.dart';
import 'stats.dart';
import 'tableau.dart';

class EquipeMatch extends StatefulWidget {
  final Match m;
  final int camp;
  final Joueur? blesse; // blessure grave : il faut choisir son remplaçant
  final Poste? posteBlesse;
  final void Function(String) annoncer;
  const EquipeMatch(this.m, this.camp, {super.key, required this.annoncer, this.blesse, this.posteBlesse});
  @override
  State<EquipeMatch> createState() => _EquipeMatchState();
}

class _EquipeMatchState extends State<EquipeMatch> {
  Joueur? choisi;
  Match get m => widget.m;
  Camp get c => m.eq(widget.camp);

  @override
  void initState() {
    super.initState();
    // Après une blessure, le remplaçant proposé par le staff est déjà sélectionné.
    if (widget.posteBlesse != null) choisi = c.terrain[widget.posteBlesse];
  }

  Poste? _posteDe(Joueur j) => c.terrain.entries.where((e) => e.value == j).firstOrNull?.key;

  void _toucher(Joueur j) {
    final raison = m.indisponible(j);
    if (raison != null) {
      _info('${j.court} : $raison');
      return;
    }
    final a = choisi;
    if (a == null || a == j || (_posteDe(a) == null && _posteDe(j) == null)) {
      setState(() => choisi = a == j ? null : j);
      return;
    }
    final texte = m.changer(widget.camp, a, j);
    if (texte == null) {
      _info('Un gardien ne peut être remplacé que par un gardien.');
      return;
    }
    widget.annoncer(texte);
    setState(() => choisi = null);
  }

  void _info(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t), duration: const Duration(seconds: 2)));

  Widget _ligne(int i, Joueur j, Poste poste, bool surTerrain, [Poste? vise]) {
    final s = m.stats[j]!;
    final raison = m.indisponible(j);
    final forme = (j.forme * (100 - (c.fatigue[j] ?? 0)) / 100).round();
    return Material(
      color: j == choisi ? const Color(0xFF6B5A12) : i.isEven ? ligneA : ligneB,
      child: InkWell(
        onTap: () => _toucher(j),
        child: Container(
          constraints: const BoxConstraints(minHeight: 30),
          child: Row(children: [
            SizedBox(width: 40, child: etiquettePoste(poste)),
            Expanded(
              child: Row(children: [
                Flexible(child: texteCellule(j.court, gras: true, align: TextAlign.left, couleur: raison != null ? Colors.white38 : null)),
                if (surTerrain && c.imposes.contains(poste)) const Icon(Icons.lock, size: 12, color: Colors.amber),
                if (s.jaunes > 0) Container(width: 8, height: 11, margin: const EdgeInsets.only(left: 4), color: Colors.yellow),
                if (s.exclusions > 0) Text(" 2'×${s.exclusions}", style: const TextStyle(fontSize: 11, color: Colors.redAccent)),
                if (m.touches.contains(j) || m.blesses.contains(j))
                  Icon(Icons.healing, size: 14, color: m.blesses.contains(j) ? Colors.redAccent : Colors.orangeAccent),
              ]),
            ),
            SizedBox(width: 60, child: Center(child: etoilesJoueur(j.noteA(vise ?? poste), taille: 11.5))),
            SizedBox(width: 40, child: texteCellule('$forme%', couleur: couleurPourcent(forme))),
            SizedBox(
                width: 44, child: texteCellule(j.poste == Poste.gb ? '${s.arrets}/${s.tirsCadresSubis}' : '${s.buts}/${s.tirs}')),
            SizedBox(width: 26, child: texteCellule('${s.minutes.round()}', couleur: Colors.white70)),
            SizedBox(
                width: 46,
                child: raison != null
                    ? texteCellule(m.blesses.contains(j) ? 'Blessé' : m.disqualifies.contains(j) ? 'Disq.' : '2 min', couleur: Colors.redAccent)
                    : celluleMoyenne(s.note(j), s.minutes >= 3)),
          ]),
        ),
      ),
    );
  }

  Widget _entete(String t) => Container(
        height: 26,
        decoration: degradeBandeau,
        child: Row(children: [
          const SizedBox(width: 6),
          Expanded(child: texteCellule(t, gras: true, align: TextAlign.left)),
          for (final (x, l) in const [('Niveau', 60.0), ('Forme', 40.0), ('Buts', 44.0), ('Min', 26.0), ('Note', 46.0)])
            SizedBox(
                width: l,
                child: Text(x, textAlign: TextAlign.center, maxLines: 1, softWrap: false, style: const TextStyle(fontSize: 11))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final terrain = [for (final p in ordrePostes) if (c.terrain[p] != null) (c.terrain[p]!, p)];
    final banc = c.feuille.where((j) => _posteDe(j) == null).toList()
      ..sort((a, b) => a.poste != b.poste ? a.poste.index - b.poste.index : b.note.compareTo(a.note));
    // Un joueur du terrain est choisi : le banc montre le niveau de chacun à SON poste.
    final pVise = choisi == null ? null : _posteDe(choisi!);
    final gauche = [_entete('SUR LE TERRAIN'), for (final (i, (j, p)) in terrain.indexed) _ligne(i, j, p, true)];
    final droite = [_entete('BANC'), for (final (i, j) in banc.indexed) _ligne(i, j, j.poste, false, pVise)];
    final b = widget.blesse;
    final remplacant = widget.posteBlesse == null ? null : c.terrain[widget.posteBlesse];
    return PopScope(
      canPop: b == null,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 38,
          automaticallyImplyLeading: false,
          title: Text(b != null ? 'Blessure grave : ${b.court}' : 'Ton équipe'),
          actions: [
            if (c.imposes.isNotEmpty && b == null)
              TextButton(onPressed: () => setState(c.imposes.clear), child: Text(ecranEtroit(context) ? 'Staff auto' : 'Rendre la main au staff')),
            if (b == null)
              TextButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StatsMatch(m))), child: const Text('Stats')),
            const BoutonRotation(),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(b == null ? 'Reprendre' : remplacant == null ? 'Continuer' : 'Valider ${remplacant.court}'),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              child: Text(
                b != null
                    ? remplacant == null
                        ? '${b.court} doit sortir et il n\'y a plus de remplaçant.'
                        : '${b.court} doit sortir. Le staff propose ${remplacant.court} : valide, ou touche un autre joueur du banc.'
                    : choisi == null
                        ? 'Touche un joueur, puis celui avec qui l\'échanger. Cadenas : changement imposé, le staff n\'y touche plus.'
                        : '${choisi!.court}${pVise != null ? ' (${nomPoste[pVise]!.toLowerCase()})' : ''} : touche maintenant le joueur à échanger.',
                style: TextStyle(fontSize: 13, color: b != null ? Colors.orangeAccent : Colors.white70),
              ),
            ),
            Expanded(
              child: ecranEtroit(context)
                  ? ListView(children: [...gauche, const SizedBox(height: 6), ...droite])
                  : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: ListView(children: gauche)),
                      const SizedBox(width: 6),
                      Expanded(child: ListView(children: droite)),
                    ]),
            ),
          ]),
        ),
      ),
    );
  }
}
