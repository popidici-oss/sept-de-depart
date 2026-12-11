// L'écran du match : tableau d'affichage, terrain animé, déroulement, mi-temps et temps morts.
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../moteur.dart';
import '../animation.dart';
import '../etat.dart';
import '../modele/carriere.dart';
import '../modele/rapport.dart' show rapportDuStaff;
import '../modele/vie.dart' show regler7m;
import '../mise_a_jour.dart' show garderEcranAllume;
import '../orientation.dart';
import 'combinaisons.dart';
import 'commun.dart';
import 'equipe_match.dart';
import 'liens.dart';
import 'sept_metres.dart';
import 'stats.dart';
import 'tableau.dart';

class EcranMatch extends StatefulWidget {
  final Match m;
  final int moi; // 0 si mon équipe reçoit, 1 sinon
  final Tactique tactiqueClub;
  const EcranMatch(this.m, this.moi, this.tactiqueClub, {super.key});
  @override
  State<EcranMatch> createState() => _EcranMatchState();
}

// Deux maillots trop proches : l'équipe qui se déplace joue en blanc (ou en sombre).
(Color, Color) couleursMatch(int a, int b) {
  int c(int x, int d) => (x >> d) & 0xFF;
  final d = sqrt(pow(c(a, 16) - c(b, 16), 2) + pow(c(a, 8) - c(b, 8), 2) + pow(c(a, 0) - c(b, 0), 2));
  if (d > 150) return (Color(a), Color(b));
  final clair = c(a, 16) + c(a, 8) + c(a, 0) > 500;
  return (Color(a), Color(clair ? 0xFF263238 : 0xFFF5F5F5));
}

Color lisible(Color c) => c.computeLuminance() < 0.06 ? Color.lerp(c, Colors.white, 0.55)! : c;

class _EcranMatchState extends State<EcranMatch> with SingleTickerProviderStateMixin {
  late final Match m = widget.m;
  late final Lecteur l = Lecteur(m);
  late final Ticker _ticker;
  late final (Color, Color) couleurs = couleursMatch(m.a.couleur, m.b.couleur);
  Duration _avant = Duration.zero;
  double vitesse = 2;
  bool pause = false;
  bool tempsMort = false;
  bool causerieAvant = true; // la causerie d'avant-match n'est pas encore faite
  bool causerieMiTemps = false; // déjà faite ?
  String? reaction;

  Camp get moi => m.eq(widget.moi);
  late final _tous = [...m.a.feuille, ...m.b.feuille];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tic)..start();
    garderEcranAllume(true);
    moi.manuel = true;
    if (Platform.environment['SEPT_ESSAI'] == 'fin') l.toutJouer();
  }

  void _tic(Duration t) {
    final dt = (t - _avant).inMicroseconds / 1e6;
    _avant = t;
    if (!equipeOuverte) _avancer(dt);
  }

  // Appelé aussi par l'écran Équipe : le match continue pendant qu'on prépare un changement.
  void _avancer(double dt) {
    if (pause || _arrete || l.fini) return;
    setState(() => l.avancer(min(dt, 0.1) * vitesse));
    // L'adversaire prend parfois un temps mort quand il encaisse une série.
    _tempsMortAdverse();
    _blessureGrave();
    _exclusion();
  }

  // ---------------------------------------------------------------- changements

  int _pagesEquipe = 0;
  bool get equipeOuverte => _pagesEquipe > 0;
  bool get _arrete => tempsMort || causerieAvant || l.attente; // les changements se font tout de suite
  final _blessuresVues = <Joueur>{};

  Future<void> _ouvrirEquipe({Joueur? blesse, Poste? poste}) async {
    setState(() => _pagesEquipe++);
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => EquipeMatch(m, widget.moi,
                blesse: blesse,
                posteBlesse: poste,
                regler7m: _regler7m,
                avancer: blesse == null ? _avancer : null,
                arrete: () => _arrete,
                entete: () => '${l.scoreA} - ${l.scoreB} · $_horloge',
                enPause: () => pause,
                basculerPause: () => setState(() => pause = !pause),
                annoncer: (t) => l.journal.insert(0, Annonce(t, widget.moi, important: true)))));
    if (mounted) setState(() => _pagesEquipe--);
  }

  Future<void> _regler7m() async {
    final club = Jeu.monde!.monClub;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => Ecran7m(club, moi.feuille, m)));
    regler7m(moi, club);
  }

  // Une blessure grave dans mon équipe arrête le match : il faut choisir le remplaçant.
  void _blessureGrave() {
    final p = l.possession;
    final j = p?.blesse;
    if (p == null || j == null || l.fini || p.finMatch || !moi.feuille.contains(j) || !m.serieuses.contains(j)) return;
    if (!l.journal.take(8).any((a) => a.texte == p.texteBlessure) || !_blessuresVues.add(j)) return;
    if (equipeOuverte) Navigator.pop(context); // l'écran Équipe laisse la place au choix du remplaçant
    _ouvrirEquipe(blesse: j, poste: p.posteBlesse);
  }

  // Si l'entraîneur l'a demandé : une exclusion dans mon équipe met le jeu en pause et ouvre l'écran Équipe.
  Possession? _exclusionVue;
  void _exclusion() {
    final p = l.possession;
    if (p == null || p.exclu == null || p == _exclusionVue || !moi.tactique.pauseExclusion || l.fini || p.finMatch) return;
    if (!moi.feuille.contains(p.exclu) || !l.journal.take(8).any((a) => a.texte == p.texteExclusion)) return;
    _exclusionVue = p;
    pause = true;
    if (!equipeOuverte) _ouvrirEquipe();
  }

  // Le staff termine le match seul.
  void _resultatFinal() {
    moi.manuel = false;
    moi.imposes.clear();
    l.toutJouer();
  }

  int _serie = 0;
  int _dernierePoss = -1;
  void _tempsMortAdverse() {
    final p = l.possession;
    if (p == null || m.possessions.length == _dernierePoss) return;
    _dernierePoss = m.possessions.length;
    final adv = 1 - widget.moi;
    if (p.but) _serie = p.att == widget.moi ? _serie + 1 : 0;
    if (_serie >= 4 && m.eq(adv).tempsMorts > 0) {
      m.eq(adv).tempsMorts--;
      _serie = 0;
      l.journal.insert(0, Annonce('Temps mort pour ${m.eq(adv).nom} : il faut casser la série adverse.', -1, important: true));
    }
  }

  @override
  void dispose() {
    garderEcranAllume(false);
    _ticker.dispose();
    super.dispose();
  }

  String get _horloge {
    final s = l.horloge.floor();
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final (ca, cb) = couleurs;
    final bas = ecranBas(context); // téléphone couché
    final etroit = !bas && MediaQuery.sizeOf(context).width < 800;
    final panneau = l.fini
        ? _resume()
        : causerieAvant
            ? _causerie()
            : (l.attente || tempsMort)
                ? _consignes()
                : _journal(ca, cb);
    final terrain = Container(
      color: const Color(0xFF1B3A1F),
      padding: const EdgeInsets.all(6),
      child: CustomPaint(painter: Terrain(l, ca, cb), size: Size.infinite),
    );
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            _tableau(ca, cb, bas),
            Expanded(
              child: etroit
                  ? Column(children: [Expanded(flex: 3, child: terrain), Expanded(flex: 2, child: panneau)])
                  : Row(children: [
                      Expanded(child: terrain),
                      SizedBox(
                        width: bas ? 290 : 360,
                        child: bas ? Column(children: [Expanded(child: panneau), _commandes(true)]) : panneau,
                      ),
                    ]),
            ),
            if (!bas) _commandes(false),
          ]),
        ),
      ),
    );
  }

  Widget _tableau(Color ca, Color cb, bool bas) => Container(
        color: Colors.black,
        padding: EdgeInsets.symmetric(vertical: bas ? 0 : 8, horizontal: 12),
        child: Row(children: [
          Expanded(
              child: TexteLie(m.a.nom,
                  consultation: true,
                  colore: false,
                  textAlign: TextAlign.right,
                  maxLines: ecranEtroit(context) ? 3 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: ecranEtroit(context) ? 13 : 18, color: lisible(ca), fontWeight: FontWeight.bold))),
          SizedBox(width: ecranEtroit(context) ? 8 : 14),
          Text('${l.scoreA} - ${l.scoreB}',
              style: TextStyle(fontSize: bas ? 24 : 30, fontWeight: FontWeight.bold, fontFeatures: const [FontFeature.tabularFigures()])),
          SizedBox(width: ecranEtroit(context) ? 8 : 14),
          Expanded(
              child: TexteLie(m.b.nom,
                  consultation: true,
                  colore: false,
                  maxLines: ecranEtroit(context) ? 3 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: ecranEtroit(context) ? 13 : 18, color: lisible(cb), fontWeight: FontWeight.bold))),
          Flex(direction: bas ? Axis.horizontal : Axis.vertical, mainAxisSize: MainAxisSize.min, spacing: bas ? 8 : 0, children: [
            Text(_horloge, style: const TextStyle(fontSize: 22, color: Colors.amber, fontFeatures: [FontFeature.tabularFigures()])),
            Text(l.fini ? 'Terminé' : (l.miTemps == 1 ? '1re mi-temps' : '2e mi-temps'), style: const TextStyle(fontSize: 11)),
          ]),
          const BoutonRotation(),
        ]),
      );

  static const _serre = ButtonStyle(
      visualDensity: VisualDensity.compact, padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10)));

  Widget _commandes(bool bas) => Container(
        color: Colors.black54,
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Wrap(alignment: WrapAlignment.center, spacing: bas ? 4 : 10, runSpacing: bas ? 0 : 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (l.fini)
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, m),
              icon: const Icon(Icons.arrow_forward),
              label: const Text('Continuer'),
            )
          else if (causerieAvant)
            OutlinedButton(
              onPressed: () => setState(() => causerieAvant = false),
              child: const Text('Pas de causerie : coup d\'envoi !'),
            )
          else if (l.attente || tempsMort)
            FilledButton.icon(
              onPressed: () => setState(() {
                if (l.attente) m.reprendre();
                l.attente = false;
                tempsMort = false;
              }),
              icon: const Icon(Icons.play_arrow),
              label: Text(l.attente ? 'Reprendre le match' : 'Fin du temps mort'),
            )
          else ...[
            IconButton.filled(
              onPressed: () => setState(() => pause = !pause),
              icon: Icon(pause ? Icons.play_arrow : Icons.pause),
            ),
            SegmentedButton<double>(
              showSelectedIcon: false,
              style: bas ? const ButtonStyle(visualDensity: VisualDensity.compact, padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6))) : null,
              segments: const [
                ButtonSegment(value: 1, label: Text('×1')),
                ButtonSegment(value: 2, label: Text('×2')),
                ButtonSegment(value: 4, label: Text('×4')),
                ButtonSegment(value: 10, label: Text('×10')),
              ],
              selected: {vitesse},
              onSelectionChanged: (s) => setState(() => vitesse = s.first),
            ),
            OutlinedButton.icon(
              onPressed: _ouvrirEquipe,
              icon: bas ? null : const Icon(Icons.groups),
              style: bas ? _serre : null,
              label: const Text('Équipe'),
            ),
            OutlinedButton.icon(
              onPressed: moi.tempsMorts > 0
                  ? () => setState(() {
                        moi.tempsMorts--;
                        tempsMort = true;
                        final ecart = widget.moi == 0 ? l.scoreA - l.scoreB : l.scoreB - l.scoreA;
                        l.journal.insert(0, Annonce(
                            'Temps mort pour ${moi.nom} : ${ecart < 0 ? 'il faut réagir, l\'entraîneur rassemble ses joueurs.' : ecart > 3 ? 'on garde la tête froide pour gérer l\'avance.' : 'moment clé, l\'entraîneur redonne ses consignes.'}',
                            -1,
                            important: true));
                      })
                  : null,
              icon: bas ? null : const Icon(Icons.timer),
              style: bas ? _serre : null,
              label: Text('${bas ? 'T. mort' : 'Temps mort'} (${moi.tempsMorts})'),
            ),
            OutlinedButton.icon(
              onPressed: () => setState(_resultatFinal),
              icon: bas ? null : const Icon(Icons.skip_next),
              style: bas ? _serre : null,
              label: Text(bas ? 'Résultat' : 'Résultat final'),
            ),
          ],
        ]),
      );

  Widget _journal(Color ca, Color cb) => Container(
        color: const Color(0xFF15181C),
        child: ListView.builder(
          padding: const EdgeInsets.all(8),
          itemCount: l.journal.length,
          itemBuilder: (_, i) {
            final an = l.journal[i];
            final c = an.equipe == 0 ? ca : an.equipe == 1 ? cb : Colors.amber;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.only(top: 5), child: CircleAvatar(radius: 4, backgroundColor: c)),
                const SizedBox(width: 8),
                Expanded(
                  child: TexteLie(an.texte,
                      key: ObjectKey(an),
                      joueurs: _tous,
                      consultation: true,
                      style: TextStyle(
                          fontWeight: an.important ? FontWeight.bold : null,
                          color: an.important ? null : Colors.white70,
                          fontSize: 15)),
                ),
              ]),
            );
          },
        ),
      );

  Widget _causerie() => Container(
        color: const Color(0xFF15181C),
        padding: const EdgeInsets.all(12),
        child: ListView(children: _tons(true)),
      );

  List<Widget> _tons(bool avant) {
    final ecart = widget.moi == 0 ? l.scoreA - l.scoreB : l.scoreB - l.scoreA;
    return [
        Text(avant ? 'Causerie d\'avant-match' : 'Causerie de mi-temps',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('Ce que tu dis aux joueurs agit selon leur personnalité.',
            style: TextStyle(fontSize: 12, color: Colors.white60)),
        const SizedBox(height: 8),
        for (final t in Ton.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: OutlinedButton(
              onPressed: () => setState(() {
                final (f, txt) = causerie(moi, t, ecart);
                m.causerie(widget.moi, f);
                reaction = txt;
                l.journal.insert(0, Annonce('Causerie : $txt', -1, important: true));
                if (avant) {
                  causerieAvant = false;
                } else {
                  causerieMiTemps = true;
                }
              }),
              child: Text(nomTon[t]!),
            ),
          ),
    ];
  }

  Widget _consignes() {
    final t = moi.tactique;
    Widget choix<T>(String label, T v, Map<T, String> noms, ValueChanged<T> f) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
            DropdownButton<T>(
              value: v,
              isExpanded: true,
              items: [for (final e in noms.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: (x) => setState(() => f(x as T)),
            ),
          ],
        );
    return Container(
      color: const Color(0xFF15181C),
      padding: const EdgeInsets.all(12),
      child: ListView(children: [
        Text(l.attente ? 'Mi-temps' : 'Temps mort', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        TexteLie('${m.a.nom} ${l.scoreA} - ${l.scoreB} ${m.b.nom}', consultation: true),
        const SizedBox(height: 10),
        if (l.attente && !causerieMiTemps) ..._tons(false),
        if (l.attente && causerieMiTemps && reaction != null)
          Text(reaction!, style: const TextStyle(color: Colors.amber)),
        FilledButton.icon(
          onPressed: _ouvrirEquipe,
          icon: const Icon(Icons.groups),
          label: const Text('Équipe et changements'),
        ),
        const SizedBox(height: 8),
        choix('Défense', t.defense, nomSysteme, (x) => t.defense = x),
        choix('Attaque', t.style, nomStyle, (x) => t.style = x),
        choix('Rythme', t.rythme, nomRythme, (x) => t.rythme = x),
        choix('7 contre 6', t.septSix, nomSeptSix, (x) => t.septSix = x),
        Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text('Défense individuelle'),
            value: t.individuelle,
            onChanged: (v) => setState(() => t.individuelle = v),
          ),
        ),
        for (final (titre, w) in [
          ('Exclusions de 2 minutes', ReglageExclusions(t, () => setState(() {}))),
          ('Combinaisons d\'attaque', ReglageCombinaisons(t, () => setState(() {}), bilan: m.bilanCombinaisons[widget.moi])),
        ])
          Material(
            type: MaterialType.transparency,
            child: ExpansionTile(tilePadding: EdgeInsets.zero, title: Text(titre), children: [w]),
          ),
        const SizedBox(height: 8),
        Text('Défense adverse : ${nomSysteme[m.eq(1 - widget.moi).tactique.defense]}',
            style: const TextStyle(fontSize: 12, color: Colors.white60)),
        const SizedBox(height: 10),
      ]),
    );
  }

  // Une ligne de statistiques (poste absent : la ligne de titres).
  Widget _ligneStats(Poste? p, String nom, String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          SizedBox(width: 40, child: p == null ? null : etiquettePoste(p)),
          const SizedBox(width: 4),
          Expanded(child: texteCellule(nom, gras: true, align: TextAlign.left, couleur: p == null ? Colors.white60 : null)),
          SizedBox(width: 76, child: texteCellule(a, couleur: p == null ? Colors.white60 : null)),
          SizedBox(width: 56, child: texteCellule(b, gras: p != null, couleur: p == null ? Colors.white60 : Colors.amber)),
        ]),
      );

  Widget _resume() {
    final homme = m.hommeDuMatch();
    Widget equipe(Camp e, int score) {
      final s = m.stats;
      final l = e.feuille.where((j) => s[j]!.minutes > 0).toList()
        ..sort((x, y) => s[y]!.note(y).compareTo(s[x]!.note(x)));
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: TexteLie(e.nom, consultation: true, style: const TextStyle(fontWeight: FontWeight.bold))),
          Text('$score', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        ]),
        _ligneStats(null, 'Joueur', 'Buts', 'Note'),
        for (final j in l)
          Lien(() => ouvrirJoueur(context, j, consultation: true), _ligneStats(j.poste, j.court,
              j.poste == Poste.gb ? '${s[j]!.arrets}/${s[j]!.tirsCadresSubis} arr.' : '${s[j]!.buts}/${s[j]!.tirs}',
              s[j]!.note(j).toStringAsFixed(1))),
        const SizedBox(height: 10),
      ]);
    }

    return Container(
      color: const Color(0xFF15181C),
      padding: const EdgeInsets.all(12),
      child: ListView(children: [
        const Text('Résumé du match', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        OutlinedButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StatsMatch(m))),
          icon: const Icon(Icons.bar_chart),
          label: const Text('Statistiques détaillées'),
        ),
        Text('Mi-temps : ${m.miA} - ${m.miB}'),
        if (m.blesses.isNotEmpty) TexteLie('Blessés : ${m.blesses.map((j) => j.court).join(', ')}', joueurs: _tous, consultation: true, style: const TextStyle(color: Colors.redAccent)),
        const SizedBox(height: 10),
        ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Rapport du staff', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 4),
                for (final l in rapportDuStaff(m, moi))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: TexteLie(l.texte, joueurs: _tous, consultation: true,
                        style: TextStyle(fontSize: 13, color: l.conseil ? Colors.lightGreenAccent : Colors.white)),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 10),
        ],
        equipe(m.a, m.scoreA),
        equipe(m.b, m.scoreB),
        Card(
          child: ListTile(
            onTap: () => ouvrirJoueur(context, homme, consultation: true),
            leading: const Icon(Icons.star, color: Colors.amber),
            title: Text('Homme du match : ${homme.complet}'),
            subtitle: Text('Note ${m.stats[homme]!.note(homme).toStringAsFixed(1)}'),
          ),
        ),
      ]),
    );
  }
}

class Terrain extends CustomPainter {
  final Lecteur l;
  final Color ca, cb;
  Terrain(this.l, this.ca, this.cb);

  @override
  void paint(Canvas canvas, Size size) {
    // Zone dessinée : le terrain (40 × 20 m) plus une marge pour le banc.
    const xMin = -2.0, xMax = 42.0, yMin = -3.0, yMax = 21.5;
    final k = min(size.width / (xMax - xMin), size.height / (yMax - yMin));
    final ox = (size.width - (xMax - xMin) * k) / 2 - xMin * k;
    final oy = (size.height - (yMax - yMin) * k) / 2 - yMin * k;
    Offset o(P p) => Offset(ox + p.x * k, oy + p.y * k);
    Offset oo(double x, double y) => o(P(x, y));

    final sol = Paint()..color = const Color(0xFF3B7A57);
    final zone = Paint()..color = const Color(0xFF2F6B8F);
    final trait = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.5, k * 0.08);
    final traitFin = Paint()
      ..color = Colors.white54
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1, k * 0.05);

    canvas.drawRect(Rect.fromPoints(oo(0, 0), oo(40, 20)), sol);

    Path zoneBut(double gx, double r) {
      final s = gx == 0 ? 1.0 : -1.0;
      final path = Path()..moveTo(o(P(gx, 8.5 - r)).dx, o(P(gx, 8.5 - r)).dy);
      path.arcTo(Rect.fromCircle(center: oo(gx, 8.5), radius: r * k), -pi / 2, s * pi / 2, false);
      path.lineTo(oo(gx + s * r, 11.5).dx, oo(gx + s * r, 11.5).dy);
      path.arcTo(Rect.fromCircle(center: oo(gx, 11.5), radius: r * k),
          s == 1 ? 0 : pi, s * pi / 2, false);
      return path;
    }

    for (final gx in [0.0, 40.0]) {
      final p6 = zoneBut(gx, 6);
      canvas.drawPath(Path.from(p6)..close(), zone);
      canvas.drawPath(p6, trait);
      canvas.save();
      canvas.clipRect(Rect.fromPoints(oo(0, 0), oo(40, 20)));
      canvas.drawPath(zoneBut(gx, 9), traitFin);
      canvas.restore();
      final s = gx == 0 ? 1.0 : -1.0;
      canvas.drawLine(oo(gx + s * 7, 9.5), oo(gx + s * 7, 10.5), trait);
      // Le but (3 m de large).
      final but = Paint()..color = Colors.white24;
      canvas.drawRect(Rect.fromPoints(oo(gx, 8.5), oo(gx - s * 1, 11.5)), but);
      canvas.drawRect(Rect.fromPoints(oo(gx, 8.5), oo(gx - s * 1, 11.5)), trait);
    }
    canvas.drawRect(Rect.fromPoints(oo(0, 0), oo(40, 20)), trait);
    canvas.drawLine(oo(20, 0), oo(20, 20), trait);
    canvas.drawCircle(oo(20, 10), k * 0.25, Paint()..color = Colors.white);

    // Banc et zone d'exclusion.
    final banc = Paint()..color = Colors.black26;
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromPoints(oo(13.5, -2.5), oo(26.5, -0.9)), Radius.circular(k * 0.3)),
        banc);

    // Joueurs.
    // Sur un petit écran, les ronds gardent une taille lisible.
    final rayon = max(k * 0.8, 10.0);
    for (final (e, couleur) in [(l.m.a, ca), (l.m.b, cb)]) {
      final texte = couleur.computeLuminance() > 0.45 ? Colors.black : Colors.white;
      for (final j in e.feuille) {
        final c = o(l.pos[j]!);
        final gb = j.poste == Poste.gb;
        if (!l.surTerrain.contains(j)) {
          // Sur le banc : petit rond pâle.
          canvas.drawCircle(c, rayon * 0.55, Paint()..color = couleur.withValues(alpha: 0.45));
          continue;
        }
        canvas.drawCircle(c + Offset(k * 0.08, k * 0.12), rayon, Paint()..color = Colors.black38);
        canvas.drawCircle(c, rayon, Paint()..color = gb ? Color.lerp(couleur, Colors.black, 0.45)! : couleur);
        canvas.drawCircle(
            c,
            rayon,
            Paint()
              ..color = l.porteur == j
                  ? Colors.yellowAccent
                  : (texte == Colors.black ? Colors.black54 : Colors.white)
              ..style = PaintingStyle.stroke
              ..strokeWidth = l.porteur == j ? k * 0.18 : k * 0.07);
        final tp = TextPainter(
          text: TextSpan(
              text: '${j.numero}',
              style: TextStyle(fontFamily: 'Roboto', color: gb ? Colors.white : texte, fontSize: max(rayon * 0.95, 12.0), fontWeight: FontWeight.bold)),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
      }
    }

    // Petit écran : le nom du porteur du ballon s'affiche en clair au-dessus de lui.
    final porteur = l.porteur;
    if (k < 14 && porteur != null && l.surTerrain.contains(porteur)) {
      final tp = TextPainter(
        text: TextSpan(
            text: porteur.court, style: const TextStyle(fontFamily: 'Roboto', color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
        textDirection: TextDirection.ltr,
      )..layout();
      final c = o(l.pos[porteur]!);
      final x = (c.dx - tp.width / 2).clamp(4.0, max(4.0, size.width - tp.width - 4)).toDouble();
      final y = max(0.0, c.dy - rayon - tp.height - 4);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x - 4, y - 1, tp.width + 8, tp.height + 2), const Radius.circular(4)),
          Paint()..color = Colors.black87);
      tp.paint(canvas, Offset(x, y));
    }

    // Ballon.
    final b = o(l.balle);
    canvas.drawCircle(b, k * 0.36, Paint()..color = const Color(0xFFFFEB3B));
    canvas.drawCircle(
        b,
        k * 0.36,
        Paint()
          ..color = Colors.black
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1, k * 0.06));
  }

  @override
  bool shouldRepaint(covariant Terrain old) => true;
}
