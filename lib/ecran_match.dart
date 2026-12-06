// L'écran du match : tableau d'affichage, terrain animé, déroulement et résumé.
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'moteur.dart';
import 'animation.dart';

// ------------------------------------------------------------------ écran du match

class EcranMatch extends StatefulWidget {
  final Match m;
  final int moi; // 0 si mon équipe reçoit, 1 si elle se déplace
  const EcranMatch(this.m, this.moi, {super.key});
  @override
  State<EcranMatch> createState() => _EcranMatchState();
}

class _EcranMatchState extends State<EcranMatch> with SingleTickerProviderStateMixin {
  late final Match m = widget.m;
  late final Lecteur l;
  Systeme? nouveauSysteme;
  late final Ticker _ticker;
  Duration _avant = Duration.zero;
  double vitesse = 2;
  bool pause = false;

  @override
  void initState() {
    super.initState();
    if (!m.premiereJouee) m.simulerMiTemps(1);
    l = Lecteur(m);
    if (Platform.environment['SEPT_ESSAI'] == 'fin') l.toutJouer();
    _ticker = createTicker(_tic)..start();
  }

  void _tic(Duration t) {
    final dt = (t - _avant).inMicroseconds / 1e6;
    _avant = t;
    if (pause || l.fini || l.attente) return;
    setState(() => l.avancer(min(dt, 0.1) * vitesse));
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  String get _horloge {
    final s = l.horloge.floor();
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final a = m.a, b = m.b;
    final ca = Color(m.couleurA), cb = Color(m.couleurB);
    return PopScope(
      canPop: false,
      child: Scaffold(
      body: Column(children: [
        // Tableau d'affichage
        Container(
          color: Colors.black,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
          child: Row(children: [
            Expanded(
                child: Text(a.nom,
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 22, color: _lisible(ca), fontWeight: FontWeight.bold))),
            const SizedBox(width: 20),
            Text('${l.scoreA}  -  ${l.scoreB}',
                style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.bold,
                    fontFeatures: [FontFeature.tabularFigures()])),
            const SizedBox(width: 20),
            Expanded(
                child: Text(b.nom,
                    style: TextStyle(fontSize: 22, color: _lisible(cb), fontWeight: FontWeight.bold))),
            Column(children: [
              Text(_horloge,
                  style: const TextStyle(
                      fontSize: 26,
                      color: Colors.amber,
                      fontFeatures: [FontFeature.tabularFigures()])),
              Text(l.fini ? 'Terminé' : (l.miTemps == 1 ? '1re mi-temps' : '2e mi-temps'),
                  style: const TextStyle(fontSize: 12)),
            ]),
          ]),
        ),
        Expanded(
          child: Row(children: [
            Expanded(
              child: Container(
                color: const Color(0xFF1B3A1F),
                padding: const EdgeInsets.all(8),
                child: CustomPaint(painter: Terrain(l), size: Size.infinite),
              ),
            ),
            SizedBox(
              width: 360,
              child: l.fini
                  ? Resume(m)
                  : l.attente
                      ? _miTemps()
                      : Journal(l, ca, cb),
            ),
          ]),
        ),
        // Commandes
        Container(
          color: Colors.black54,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (l.attente)
              FilledButton.icon(
                onPressed: _reprendre,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Reprendre le match'),
              )
            else if (!l.fini) ...[
              IconButton.filled(
                onPressed: () => setState(() => pause = !pause),
                icon: Icon(pause ? Icons.play_arrow : Icons.pause),
                tooltip: pause ? 'Reprendre' : 'Pause',
              ),
              const SizedBox(width: 16),
              const Text('Vitesse :'),
              const SizedBox(width: 8),
              SegmentedButton<double>(
                segments: const [
                  ButtonSegment(value: 1, label: Text('×1')),
                  ButtonSegment(value: 2, label: Text('×2')),
                  ButtonSegment(value: 4, label: Text('×4')),
                  ButtonSegment(value: 10, label: Text('×10')),
                ],
                selected: {vitesse},
                onSelectionChanged: (s) => setState(() => vitesse = s.first),
              ),
              const SizedBox(width: 16),
              OutlinedButton.icon(
                onPressed: () => setState(l.toutJouer),
                icon: const Icon(Icons.skip_next),
                label: const Text('Résultat final'),
              ),
            ] else
              FilledButton.icon(
                onPressed: () => Navigator.pop(context, m),
                icon: const Icon(Icons.arrow_forward),
                label: const Text('Continuer'),
              ),
          ]),
        ),
      ]),
    ),
    );
  }

  void _reprendre() {
    setState(() {
      if (nouveauSysteme != null) m.eq(widget.moi).systeme = nouveauSysteme!;
      m.simulerMiTemps(2);
      l.attente = false;
    });
  }

  Widget _miTemps() {
    final e = m.eq(widget.moi);
    final s = nouveauSysteme ?? e.systeme;
    final st = m.stats;
    final buteurs = e.champ.where((j) => st[j]!.tirs > 0).toList()
      ..sort((x, y) => st[y]!.buts.compareTo(st[x]!.buts));
    final gb = st[e.gardien]!;
    return Container(
      color: const Color(0xFF15181C),
      padding: const EdgeInsets.all(14),
      child: ListView(children: [
        const Text('Mi-temps', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Text('${m.a.nom} ${m.miA} - ${m.miB} ${m.b.nom}'),
        const SizedBox(height: 14),
        const Text('Tes joueurs en première période :',
            style: TextStyle(fontWeight: FontWeight.bold)),
        for (final j in buteurs)
          Text('  ${j.court} (${abrPoste[j.poste]}) : ${pluriel(st[j]!.buts, 'but')} / ${pluriel(st[j]!.tirs, 'tir')}',
              style: const TextStyle(fontSize: 13)),
        Text('  Gardien : ${pluriel(gb.arrets, 'arrêt')}', style: const TextStyle(fontSize: 13)),
        const SizedBox(height: 16),
        const Text('Consignes pour la deuxième période :',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text('Défense :'),
        DropdownButton<Systeme>(
          value: s,
          isExpanded: true,
          items: [
            for (final x in Systeme.values)
              DropdownMenuItem(value: x, child: Text(nomSysteme[x]!)),
          ],
          onChanged: (x) => setState(() => nouveauSysteme = x),
        ),
        Text(aideSysteme[s]!, style: const TextStyle(fontSize: 12, color: Colors.white60)),
        const SizedBox(height: 10),
        Text('Défense adverse : ${nomSysteme[m.eq(1 - widget.moi).systeme]}',
            style: const TextStyle(fontSize: 12, color: Colors.white60)),
      ]),
    );
  }
}

// Une couleur sombre reste lisible sur fond noir.
Color _lisible(Color c) =>
    c.computeLuminance() < 0.06 ? Color.lerp(c, Colors.white, 0.55)! : c;

class Journal extends StatelessWidget {
  final Lecteur l;
  final Color a, b;
  const Journal(this.l, this.a, this.b, {super.key});
  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF15181C),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Padding(
          padding: EdgeInsets.all(10),
          child: Text('Déroulement du match', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: l.journal.length,
            itemBuilder: (_, i) {
              final an = l.journal[i];
              final c = an.equipe == 0
                  ? a
                  : an.equipe == 1
                      ? b
                      : Colors.amber;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: CircleAvatar(radius: 4, backgroundColor: c),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(an.texte,
                        style: TextStyle(
                            fontWeight: an.important ? FontWeight.bold : null,
                            color: an.important ? null : Colors.white70)),
                  ),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }
}

String pluriel(int n, String mot) => '$n $mot${n > 1 ? 's' : ''}';

class Resume extends StatelessWidget {
  final Match m;
  const Resume(this.m, {super.key});
  @override
  Widget build(BuildContext context) {
    final homme = m.hommeDuMatch();
    Widget equipe(Equipe e, int score, Color couleur) {
      final s = m.stats;
      final champ = e.champ..sort((x, y) => s[y]!.buts.compareTo(s[x]!.buts));
      final gb = s[e.gardien]!;
      final pc = gb.tirsCadresSubis == 0 ? 0 : (100 * gb.arrets / gb.tirsCadresSubis).round();
      final excl = e.champ.fold(0, (t, j) => t + s[j]!.exclusions);
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(radius: 6, backgroundColor: couleur),
          const SizedBox(width: 6),
          Expanded(child: Text(e.nom, style: const TextStyle(fontWeight: FontWeight.bold))),
          Text('$score', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        ]),
        for (final j in champ)
          if (s[j]!.tirs > 0)
            Text('  ${j.court} (${abrPoste[j.poste]}) : ${pluriel(s[j]!.buts, 'but')} / ${pluriel(s[j]!.tirs, 'tir')}'
                '${s[j]!.septM > 0 ? '  (7 m : ${s[j]!.septMBut}/${s[j]!.septM})' : ''}',
                style: const TextStyle(fontSize: 13)),
        Text('  Gardien ${e.gardien.court} : ${pluriel(gb.arrets, 'arrêt')} ($pc %)',
            style: const TextStyle(fontSize: 13)),
        Text('  Exclusions : $excl', style: const TextStyle(fontSize: 13)),
        const SizedBox(height: 12),
      ]);
    }

    return Container(
      color: const Color(0xFF15181C),
      padding: const EdgeInsets.all(12),
      child: ListView(children: [
        const Text('Résumé du match',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        Text('Mi-temps : ${m.miA} - ${m.miB}'),
        const SizedBox(height: 12),
        equipe(m.a, m.scoreA, Color(m.couleurA)),
        equipe(m.b, m.scoreB, Color(m.couleurB)),
        Card(
          child: ListTile(
            leading: const Icon(Icons.star, color: Colors.amber),
            title: Text('Homme du match : ${homme.prenom} ${homme.nom}'),
            subtitle: Text(homme.poste == Poste.gb
                ? pluriel(m.stats[homme]!.arrets, 'arrêt')
                : pluriel(m.stats[homme]!.buts, 'but')),
          ),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ dessin du terrain

class Terrain extends CustomPainter {
  final Lecteur l;
  Terrain(this.l);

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
    final rayon = k * 0.8;
    for (final (e, couleur) in [(l.m.a, Color(l.m.couleurA)), (l.m.b, Color(l.m.couleurB))]) {
      final texte = couleur.computeLuminance() > 0.45 ? Colors.black : Colors.white;
      for (final j in e.joueurs) {
        final c = o(l.pos[j]!);
        final gb = j.poste == Poste.gb;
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
              style: TextStyle(color: gb ? Colors.white : texte, fontSize: rayon * 0.95, fontWeight: FontWeight.bold)),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
      }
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
