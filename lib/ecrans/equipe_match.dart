// L'équipe pendant le match : les joueurs sur le terrain et le banc, avec leurs statistiques et
// leur forme du moment. On touche un joueur puis un autre pour les échanger. Le match continue
// pendant ce temps ; le changement se fait à la prochaine attaque placée.
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../moteur.dart';
import '../orientation.dart';
import '../theme.dart';
import 'combinaisons.dart';
import 'commun.dart';
import 'liens.dart';
import 'stats.dart';
import 'tableau.dart';

class EquipeMatch extends StatefulWidget {
  final Match m;
  final int camp;
  final Joueur? blesse; // blessure grave : il faut choisir son remplaçant
  final Poste? posteBlesse;
  final void Function(String) annoncer;
  final VoidCallback? regler7m; // ouvre les listes pour les jets de 7 m
  final void Function(double)? avancer; // fait continuer le match pendant que cet écran est ouvert
  final bool Function()? arrete; // mi-temps ou temps mort : changements immédiats
  final String Function()? entete; // score et chronomètre
  final bool Function()? enPause;
  final VoidCallback? basculerPause;
  const EquipeMatch(this.m, this.camp, {super.key, required this.annoncer, this.regler7m, this.avancer, this.arrete, this.entete, this.enPause, this.basculerPause, this.blesse, this.posteBlesse});
  @override
  State<EquipeMatch> createState() => _EquipeMatchState();
}

const _compact = ButtonStyle(
    visualDensity: VisualDensity.compact,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)));

class _EquipeMatchState extends State<EquipeMatch> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _avant = Duration.zero;
  bool get _immediat => widget.blesse != null || (widget.arrete?.call() ?? true);

  void _tic(Duration t) {
    final dt = (t - _avant).inMicroseconds / 1e6;
    _avant = t;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    widget.avancer?.call(dt);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  Joueur? choisi;
  double _hLigne = 30; // écran couché : réduite pour que tout tienne sans défiler
  Match get m => widget.m;
  Camp get c => m.eq(widget.camp);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tic);
    if (widget.avancer != null) _ticker.start();
    // Après une blessure, le remplaçant proposé par le staff est déjà sélectionné.
    if (widget.posteBlesse != null) choisi = c.terrain[widget.posteBlesse];
  }

  Poste? _posteDe(Joueur j) => c.terrain.entries.where((e) => e.value == j).firstOrNull?.key;

  void _toucher(Joueur j) {
    final raison = m.indisponible(j);
    if (raison != null && !(m.estExclu(j) && widget.blesse == null)) {
      _info('${j.court} : $raison');
      return;
    }
    final a = choisi;
    if (a == null || a == j || (_posteDe(a) == null && _posteDe(j) == null)) {
      setState(() => choisi = a == j ? null : j);
      return;
    }
    // Choisir qui entrera après une exclusion ne change rien au jeu en cours : c'est noté tout de suite.
    final pourPlusTard = (m.estExclu(a) && _posteDe(j) == null) || (m.estExclu(j) && _posteDe(a) == null);
    if (_immediat || pourPlusTard) {
      final texte = m.changer(widget.camp, a, j);
      if (texte == null) {
        _info('Changement impossible.');
        return;
      }
      c.enAttente.removeWhere((p) => {p.$1, p.$2}.intersection({a, j}).isNotEmpty);
      widget.annoncer(texte);
      if (pourPlusTard) _info(texte.substring(texte.indexOf(' ') + 1));
    } else if (!m.demander(widget.camp, a, j)) {
      _info(m.indisponible(a) != null ? '${a.court} : ${m.indisponible(a)}' : 'Changement impossible.');
      return;
    }
    setState(() => choisi = null);
  }

  void _info(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t), duration: const Duration(seconds: 2)));

  // Un mot à un seul joueur, une fois par mi-temps.
  void _parler(Joueur j, Discours d) {
    final texte = m.parler(j, d);
    if (texte == null) {
      _info('Tu as déjà parlé à ${j.court} pendant cette mi-temps.');
      return;
    }
    widget.annoncer('${d == Discours.feliciter ? 'Félicitations' : 'Remontée de bretelles'} : $texte');
    _info(texte);
    setState(() {});
  }

  Widget _ligne(int i, Joueur j, Poste poste, bool surTerrain, [Poste? vise]) {
    final s = m.stats[j]!;
    final raison = m.indisponible(j);
    final forme = (j.forme * (100 - (c.fatigue[j] ?? 0)) / 100).round();
    return Material(
      color: j == choisi ? const Color(0xFF6B5A12) : i.isEven ? ligneA : ligneB,
      child: InkWell(
        onTap: () => _toucher(j),
        child: Container(
          height: _hLigne,
          child: Row(children: [
            SizedBox(width: 40, child: etiquettePoste(poste)),
            Expanded(
              child: Row(children: [
                Flexible(child: texteCellule(j.court, gras: true, align: TextAlign.left, couleur: raison != null ? Colors.white38 : null)),
                if (m.entrantPour(j) != null)
                  Flexible(child: Text(' puis ${m.entrantPour(j)!.court}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.lightBlueAccent))),
                if (c.enAttente.any((p) => p.$1 == j || p.$2 == j)) const Icon(Icons.swap_horiz, size: 16, color: Colors.lightBlueAccent)
                else if (surTerrain && c.imposes.contains(poste)) const Icon(Icons.lock, size: 12, color: Colors.amber),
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
                    : celluleMoyenne(s.note(j), s.note(j) > 0)),
          ]),
        ),
      ),
    );
  }

  Widget _entete(String t) => Container(
        height: _hLigne < 30 ? 22 : 26,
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
    List<Widget> gauche() => [_entete('SUR LE TERRAIN'), for (final (i, (j, p)) in terrain.indexed) _ligne(i, j, p, true)];
    List<Widget> droite() => [_entete('BANC'), for (final (i, j) in banc.indexed) _ligne(i, j, j.poste, false, pVise)];
    final b = widget.blesse;
    final remplacant = widget.posteBlesse == null ? null : c.terrain[widget.posteBlesse];
    final etroit = ecranEtroit(context);
    final consigne = Text(
                b != null
                    ? remplacant == null
                        ? '${b.court} doit sortir et il n\'y a plus de remplaçant.'
                        : '${b.court} doit sortir. Le staff propose ${remplacant.court} : valide, ou touche un autre joueur du banc.'
                    : choisi == null && c.enAttente.isNotEmpty
                        ? 'À ta prochaine attaque (hors contre-attaque) : ${c.enAttente.map((p) => '${p.$1.court} / ${p.$2.court}').join(', ')}. Redemande-le pour annuler.'
                    : choisi != null && m.estExclu(choisi!)
                        ? '${choisi!.court} est exclu. Banc : celui qui entrera ensuite à sa place. Terrain : celui qui prend son poste (le sien reste vide).'
                    : choisi == null
                        ? 'Touche un joueur pour lui parler ou l\'échanger avec un autre. Cadenas : changement imposé, le staff n\'y touche plus.'
                        : '${choisi!.court}${pVise != null ? ' (${nomPoste[pVise]!.toLowerCase()})' : ''} : touche maintenant le joueur à échanger.',
                maxLines: etroit ? null : 2,
                overflow: etroit ? null : TextOverflow.ellipsis,
                style: TextStyle(fontSize: etroit ? 13 : 12, height: etroit ? null : 1.15, color: b != null ? Colors.orangeAccent : Colors.white70),
              );
    final boutons = Wrap(spacing: 6, runSpacing: 4, children: [
                  if (choisi != null) ...[
                    OutlinedButton(
                        style: _compact,
                        onPressed: () => ouvrirJoueur(context, choisi!, consultation: true),
                        child: const Text('Fiche')),
                    for (final (d, t) in const [(Discours.feliciter, 'Féliciter'), (Discours.recadrer, 'Remonter les bretelles')])
                      OutlinedButton(
                          style: _compact,
                          onPressed: m.peutParler(choisi!) ? () => _parler(choisi!, d) : null,
                          child: Text(t)),
                  ] else if (widget.regler7m != null) ...[
                    OutlinedButton(
                        style: _compact,
                        onPressed: () async {
                          await annoncerCombinaison(context, c);
                          if (mounted) setState(() {});
                        },
                        child: Text(c.annoncee == null ? 'Combinaison' : infoCombinaison[c.annoncee]!.$1)),
                    OutlinedButton(
                        style: _compact,
                        onPressed: widget.regler7m,
                        child: const Text('Jets de 7 m')),
                  ],
                ]);
    return PopScope(
      canPop: b == null,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 38,
          automaticallyImplyLeading: false,
          title: Text(b != null ? 'Blessure grave : ${b.court}' : widget.entete?.call() ?? 'Ton équipe'),
          actions: [
            if (b == null && !_immediat && widget.enPause != null)
              IconButton(
                  tooltip: widget.enPause!() ? 'Reprendre le jeu' : 'Pause',
                  onPressed: () => setState(widget.basculerPause!),
                  icon: Icon(widget.enPause!() ? Icons.play_arrow : Icons.pause)),
            if (c.imposes.isNotEmpty && b == null)
              TextButton(onPressed: () => setState(c.imposes.clear), child: Text(ecranEtroit(context) ? 'Staff auto' : 'Rendre la main au staff')),
            if (b == null)
              TextButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StatsMatch(m))), child: const Text('Stats')),
            const BoutonRotation(),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(b == null ? 'Retour' : remplacant == null ? 'Continuer' : 'Valider ${remplacant.court}'),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Column(children: [
            if (etroit) ...[
              Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), child: consigne),
              if (b == null) Padding(padding: const EdgeInsets.only(left: 8, right: 8, bottom: 3), child: boutons),
            ] else
              // Couché : consigne et boutons sur une seule ligne, de hauteur fixe.
              SizedBox(
                height: 34,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(children: [Expanded(child: consigne), if (b == null) ...[const SizedBox(width: 8), boutons]]),
                ),
              ),
            Expanded(
              child: LayoutBuilder(builder: (context, b) {
                final n = terrain.length > banc.length ? terrain.length : banc.length;
                _hLigne = etroit || n == 0 || 26 + 30.0 * n <= b.maxHeight ? 30 : ((b.maxHeight - 22) / n).clamp(23.0, 29.9);
                return etroit
                    ? ListView(children: [...gauche(), const SizedBox(height: 6), ...droite()])
                    : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: ListView(padding: EdgeInsets.zero, children: gauche())),
                        const SizedBox(width: 6),
                        Expanded(child: ListView(padding: EdgeInsets.zero, children: droite())),
                      ]);
              }),
            ),
          ]),
        ),
      ),
    );
  }
}
