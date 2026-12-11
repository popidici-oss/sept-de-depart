// Deux demi-terrains : l'attaque (qui joue à quel poste) et la défense (qui défend où, et quels
// défenseurs entrent à la place de quels attaquants). On touche un rond pour choisir le joueur.
import 'dart:math';
import 'package:flutter/material.dart';
import '../animation.dart' show positionsAttaque, defenseSchema, ligne6;
import '../moteur.dart' show Camp;
import '../modele/joueur.dart';
import '../modele/club.dart';
import '../modele/monde.dart';
import 'commun.dart' show etoiles, BarreForme;

const _largeur = 20.0, _profondeur = 13.0;

// Les deux demi-terrains, côte à côte sur un écran large ; sur téléphone, un sélecteur
// « Attaque | Défense » comme dans les jeux mobiles de gestion.
class DemiTerrains extends StatefulWidget {
  final Monde m;
  final Camp camp; // l'équipe telle qu'elle jouerait aujourd'hui
  final VoidCallback change;
  const DemiTerrains(this.m, this.camp, this.change, {super.key});
  @override
  State<DemiTerrains> createState() => _DemiTerrainsState();
}

class _DemiTerrainsState extends State<DemiTerrains> {
  bool _defenseVue = false;
  Monde get m => widget.m;
  Camp get camp => widget.camp;
  void change() => widget.change();
  Club get c => m.monClub;
  List<Joueur> get _eff => m.effectifDe(m.moi);
  List<Joueur> get _dispos => [for (final j in _eff) if (j.disponible && !j.reserve) j];

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, bc) {
        final large = bc.maxWidth >= 620;
        final sys = nomSysteme[c.tactique.defense]!.split(' ').first;
        final att = _cadre(context, large ? 'Attaque : touche un poste' : null, _attaque(context));
        final def = _cadre(context, large ? 'Défense $sys : touche une place' : null, _defense(context));
        if (large) {
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: att), const SizedBox(width: 8), Expanded(child: def)]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SegmentedButton<bool>(
            segments: [
              const ButtonSegment(value: false, label: Text('Attaque'), icon: Icon(Icons.sports_handball, size: 18)),
              ButtonSegment(value: true, label: Text('Défense $sys'), icon: const Icon(Icons.shield, size: 18)),
            ],
            selected: {_defenseVue},
            showSelectedIcon: false,
            onSelectionChanged: (x) => setState(() => _defenseVue = x.first),
          ),
          const SizedBox(height: 6),
          // Sur un téléphone couché, le terrain ne doit pas dépasser la hauteur de l'écran.
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: (MediaQuery.sizeOf(context).height - 90).clamp(260, 2000) * _largeur / _profondeur),
              child: _defenseVue ? def : att,
            ),
          ),
          Text(_defenseVue ? 'Touche une place pour choisir qui y défend.' : 'Touche un poste pour choisir qui y joue.',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.white60)),
        ]);
      });

  Widget _cadre(BuildContext context, String? titre, Widget terrain) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (titre != null) ...[Text(titre, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)), const SizedBox(height: 4)],
        AspectRatio(aspectRatio: _largeur / _profondeur, child: terrain),
      ]);

  // ------------------------------------------------------------------ attaque

  Widget _attaque(BuildContext context) => LayoutBuilder(builder: (context, bc) {
        final w = bc.maxWidth, h = bc.maxHeight;
        // But en haut ; vu de derrière les attaquants : l'ailier gauche est à gauche.
        Offset pos(double u, double v) => Offset(v / _largeur * w, u / _profondeur * h);
        return Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _Terrain(butEnHaut: true))),
          for (final p in ordrePostes)
            _rond(
              context,
              p == Poste.gb ? pos(0.6, 10) : pos(positionsAttaque[p]!.$1 + (p == Poste.aig || p == Poste.aid ? 0.6 : 0), positionsAttaque[p]!.$2),
              w,
              haut: abrPoste[p]!,
              joueur: camp.terrain[p],
              choisi: _titulaireChoisi(p) != null,
              bas: camp.terrain[p] == null || camp.terrain[p]!.poste == p ? null : 'habitude ${camp.terrain[p]!.familiarite(p)} %',
              toucher: () => _choisirAttaquant(context, p),
            ),
        ]);
      });

  Poste _posteDe(Joueur j) => c.postesTitulaires[j.id] ?? j.poste;
  Joueur? _titulaireChoisi(Poste p) => _eff.where((j) => c.titulaires.contains(j.id) && _posteDe(j) == p).firstOrNull;

  Future<void> _choisirAttaquant(BuildContext context, Poste p) async {
    final candidats = [for (final j in _dispos) if ((j.poste == Poste.gb) == (p == Poste.gb) && j.poste != Poste.def || (j.poste == Poste.def && p == Poste.piv)) j]
      ..sort((a, b) => b.noteA(p).compareTo(a.noteA(p)));
    final choix = await _liste(context, '${nomPoste[p]} : qui joue ?', [
      _Choix(null, 'Automatique', 'Le staff choisit selon la forme (aujourd\'hui : ${camp.terrain[p]?.complet ?? '—'})', -1),
      for (final (i, j) in candidats.indexed)
        _Choix(
          j,
          j.complet,
          [
            abrPoste[j.poste]!,
            if (j.poste != p) 'habitude ${j.familiarite(p)} %',
            for (final e in camp.terrain.entries) if (e.value == j && e.key != p) 'joue ${abrPoste[e.key]}',
          ].join(' · '),
          j.id,
          note: j.noteA(p),
          conseille: i == 0,
          actuel: camp.terrain[p] == j,
        ),
    ]);
    if (choix == null) return;
    final ancien = _titulaireChoisi(p);
    if (ancien != null) {
      c.titulaires.remove(ancien.id);
      c.postesTitulaires.remove(ancien.id);
    }
    if (choix >= 0) {
      // Il quitte le poste où il était titulaire, s'il en avait un autre.
      c.titulaires.remove(choix);
      c.titulaires.add(choix);
      final j = _eff.firstWhere((x) => x.id == choix);
      if (j.poste == p) {
        c.postesTitulaires.remove(choix);
      } else {
        c.postesTitulaires[choix] = p;
      }
      // Un défenseur qui entrait en défense et devient titulaire n'entre plus en rotation.
      c.rotations.removeWhere((_, id) => id == choix);
    }
    change();
  }

  // ------------------------------------------------------------------ défense

  // Le poste d'attaque dont le joueur (ou son remplaçant en défense) tient cette place.
  Poste? _posteDeLaPlace(PlaceDef pl) =>
      ordrePostes.skip(1).where((p) => (c.rotationsAuto ? camp.placeDe(p) : (c.placesDef[p] ?? placeNaturelle[p])) == pl).firstOrNull;

  Joueur? _specialiste(Poste p) {
    if (c.rotationsAuto) return camp.enDefense[p];
    final id = c.rotations[p];
    return _dispos.where((j) => j.id == id && !camp.terrain.values.contains(j)).firstOrNull;
  }

  Widget _defense(BuildContext context) => LayoutBuilder(builder: (context, bc) {
        final w = bc.maxWidth, h = bc.maxHeight;
        // But en bas ; vu de derrière notre but : la place de gauche est à gauche.
        Offset pos(double u, double v) => Offset((1 - v / _largeur) * w, (1 - u / _profondeur) * h);
        return Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _Terrain(butEnHaut: false))),
          _rond(context, pos(0.6, 10), w, haut: 'GB', joueur: camp.terrain[Poste.gb], choisi: false, toucher: null),
          for (final (pl, v, u) in defenseSchema[c.tactique.defense]!)
            Builder(builder: (context) {
              final p = _posteDeLaPlace(pl);
              final spe = p == null ? null : _specialiste(p);
              final att = p == null ? null : camp.terrain[p];
              return _rond(
                context,
                pos((u ?? ligne6(v)) + 0.7, v),
                w,
                haut: _court(nomPlace(pl, c.tactique.defense)),
                joueur: spe ?? att,
                choisi: !c.rotationsAuto,
                rotation: spe != null,
                bas: spe != null && att != null ? 'pour ${att.court}' : null,
                toucher: p == null ? null : () => _choisirDefenseur(context, pl, p),
              );
            }),
        ]);
      });

  String _court(String nom) => nom
      .replaceAll('Extérieur', 'Ext.')
      .replaceAll('Central', 'Centre')
      .replaceAll(' (avancé central)', '')
      .replaceAll(' (le « 0 »)', '');

  // Passer en réglage manuel en partant de ce que faisait le staff.
  void _manuel() {
    if (!c.rotationsAuto) return;
    c.rotationsAuto = false;
    c.rotations
      ..clear()
      ..addAll(camp.enDefense.map((p, j) => MapEntry(p, j.id)));
  }

  Future<void> _choisirDefenseur(BuildContext context, PlaceDef pl, Poste p) async {
    final sys = c.tactique.defense;
    final att = camp.terrain[p];
    final spe = _specialiste(p);
    final banc = [
      for (final j in _dispos)
        if (j.poste != Poste.gb && !camp.terrain.values.contains(j) && j != spe) j
    ]..sort((a, b) => valeurDefense(b, pl, sys).compareTo(valeurDefense(a, pl, sys)));
    final autres = [for (final q in ordrePostes.skip(1)) if (q != p && camp.terrain[q] != null) q];
    final meilleur = banc.firstOrNull;
    final choix = await _liste(context, '${nomPlace(pl, sys)} : qui défend ici ?', [
      if (spe != null && att != null)
        _Choix(att, '${att.complet} défend lui-même', 'Plus de rotation : ${spe.court} reste sur le banc', -1, note: valeurDefense(att, pl, sys)),
      for (final j in banc)
        _Choix(j, 'Faire entrer ${j.complet}', '${abrPoste[j.poste]}${att == null ? '' : ' · remplace ${att.court} à chaque défense'}', j.id,
            note: valeurDefense(j, pl, sys), conseille: j == meilleur && valeurDefense(j, pl, sys) > valeurDefense((spe ?? att)!, pl, sys)),
      for (final q in autres)
        _Choix(_specialiste(q) ?? camp.terrain[q]!, (_specialiste(q) ?? camp.terrain[q]!).complet,
            'Échange : il défend en ce moment en ${_court(nomPlace(_placeActuelle(q), sys)).toLowerCase()}', -10 - q.index,
            note: valeurDefense(_specialiste(q) ?? camp.terrain[q]!, pl, sys)),
    ], legende: 'Étoiles : ce que vaut le joueur à cette place (vitesse et interceptions aux extérieurs, duels et contres aux demis, force, contres et taille au centre, vitesse et interceptions pour un avancé).');
    if (choix == null) return;
    _manuel();
    if (choix == -1) {
      c.rotations.remove(p);
    } else if (choix <= -10) {
      final q = Poste.values[-10 - choix];
      final pq = _placeActuelle(q);
      c.placesDef[q] = pl;
      c.placesDef[p] = pq;
    } else {
      c.rotations.removeWhere((_, id) => id == choix);
      c.rotations[p] = choix;
    }
    // Rien à garder si chacun est à sa place habituelle.
    if (ordrePostes.skip(1).every((q) => (c.placesDef[q] ?? placeNaturelle[q]) == placeNaturelle[q])) c.placesDef.clear();
    change();
  }

  PlaceDef _placeActuelle(Poste q) => c.rotationsAuto ? camp.placeDe(q) : (c.placesDef[q] ?? placeNaturelle[q]!);

  // ------------------------------------------------------------------ commun

  Widget _rond(BuildContext context, Offset o, double largeur,
      {required String haut, required Joueur? joueur, required bool choisi, bool rotation = false, String? bas, VoidCallback? toucher}) {
    final r = (largeur / 30).clamp(10.0, 17.0);
    const lw = 88.0;
    return Positioned(
      left: o.dx - lw / 2,
      top: o.dy - r - 12,
      width: lw,
      child: GestureDetector(
        onTap: toucher,
        behavior: HitTestBehavior.opaque,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(haut, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: Colors.white70)),
          Container(
            width: r * 2,
            height: r * 2,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: rotation ? const Color(0xFF8A3B12) : const Color(0xFF1F5E99),
              border: Border.all(color: choisi ? Colors.amberAccent : Colors.white70, width: choisi ? 2 : 1),
            ),
            child: Text(joueur == null ? '—' : '${joueur.numero}',
                style: TextStyle(fontSize: r * 0.8, fontWeight: FontWeight.bold, color: Colors.white)),
          ),
          Container(
            color: Colors.black54,
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Text(joueur?.court ?? 'personne',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.white)),
          ),
          if (bas != null)
            Text(bas, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9.5, color: Colors.amberAccent)),
        ]),
      ),
    );
  }

  // Le panneau qui monte du bas de l'écran : une fiche par joueur, le meilleur choix en tête.
  Future<int?> _liste(BuildContext context, String titre, List<_Choix> choix, {String? legende}) => showModalBottomSheet<int>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: const Color(0xFF14273A),
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85, maxWidth: 640),
        builder: (context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Text(titre, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
          if (legende != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Text(legende, style: const TextStyle(fontSize: 11, color: Colors.white54)),
            ),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final x in choix) _fiche(context, x),
            ]),
          ),
        ]),
      );

  Widget _fiche(BuildContext context, _Choix x) {
    final j = x.joueur;
    return InkWell(
      onTap: () => Navigator.pop(context, x.valeur),
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: x.actuel ? Colors.white10 : null,
          border: const Border(bottom: BorderSide(color: Colors.white12)),
        ),
        child: Row(children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: j == null ? Colors.white12 : const Color(0xFF1F5E99),
              border: Border.all(color: Colors.white54),
            ),
            child: j == null
                ? const Icon(Icons.auto_mode, size: 18)
                : Text('${j.numero}', style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(x.titre, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold))),
                if (x.conseille) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    color: const Color(0xFF2E7D32),
                    child: const Text('Conseillé', style: TextStyle(fontSize: 10)),
                  ),
                ],
                if (x.actuel) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.check, size: 16, color: Colors.greenAccent)),
              ]),
              if (x.detail.isNotEmpty)
                Text(x.detail, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.white70)),
            ]),
          ),
          if (x.note != null)
            SizedBox(
              width: 104,
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                etoiles(etoilesNiveau(x.note!)),
                if (j != null) BarreForme(j.forme),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _Choix {
  final Joueur? joueur;
  final String titre, detail;
  final int valeur;
  final double? note;
  final bool conseille, actuel;
  _Choix(this.joueur, this.titre, this.detail, this.valeur, {this.note, this.conseille = false, this.actuel = false});
}

// Un demi-terrain : zone des 6 m, ligne des 9 m en pointillés, le but.
class _Terrain extends CustomPainter {
  final bool butEnHaut;
  _Terrain({required this.butEnHaut});

  @override
  void paint(Canvas canvas, Size s) {
    final sx = s.width / _largeur, sy = s.height / _profondeur;
    Offset o(double u, double v) => Offset(v * sx, (butEnHaut ? u : _profondeur - u) * sy);
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF1C4F7A));
    Path zone(double marge) {
      final path = Path()..moveTo(o(0, 0).dx, o(0, 0).dy);
      for (var v = 0.0; v <= _largeur + 0.001; v += 0.25) {
        final dv = v < 8.5 ? 8.5 - v : (v > 11.5 ? v - 11.5 : 0.0);
        final r = 6 + marge;
        final u = dv >= r ? 0.0 : sqrt(r * r - dv * dv);
        final p = o(u, v);
        path.lineTo(p.dx, p.dy);
      }
      return path;
    }

    final six = zone(0)..lineTo(o(0, _largeur).dx, o(0, _largeur).dy)..close();
    canvas.drawPath(six, Paint()..color = const Color(0xFFB8732F));
    final trait = Paint()
      ..color = Colors.white70
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawPath(zone(0), trait);
    // Ligne des 9 m en pointillés.
    final neuf = zone(3).computeMetrics();
    for (final mesure in neuf) {
      for (var d = 0.0; d < mesure.length; d += 10) {
        canvas.drawPath(mesure.extractPath(d, d + 5), trait..strokeWidth = 1.2);
      }
    }
    canvas.drawRect(Rect.fromPoints(o(0, 0), o(_profondeur, _largeur)), trait..strokeWidth = 2);
    // Le but.
    canvas.drawLine(o(0, 8.5), o(0, 11.5), Paint()
      ..color = Colors.white
      ..strokeWidth = 5);
  }

  @override
  bool shouldRepaint(_Terrain old) => old.butEnHaut != butEnHaut;
}

