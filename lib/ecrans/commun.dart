// Petits éléments d'affichage partagés par les écrans.
import 'package:flutter/material.dart';
import '../modele/joueur.dart';
import '../theme.dart';

String pluriel(int n, String mot) => '$n $mot${n > 1 ? 's' : ''}';

String euros(num v) {
  final s = v.round().abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
    b.write(s[i]);
  }
  return '${v < 0 ? '-' : ''}$b €';
}

Future<bool> confirmer(BuildContext context, String titre, String texte, String ok) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(titre),
        content: Text(texte),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(ok)),
        ],
      ),
    ) ??
    false;

Future<void> information(BuildContext context, String titre, String texte) => showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(titre),
        content: SingleChildScrollView(child: Text(texte)),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
      ),
    );

// Une valeur, éventuellement floue (les recruteurs ne savent pas tout).
String valeur(int v, int flou) {
  if (flou == 0) return '$v';
  final e = (flou * 1.5).round();
  final a = (v - e).clamp(1, 20), b = (v + e).clamp(1, 20);
  return '$a-$b';
}

Color couleurValeur(int v) => v >= 16
    ? Colors.greenAccent
    : v >= 12
        ? Colors.lightGreen
        : v >= 8
            ? Colors.white
            : v >= 5
                ? Colors.orangeAccent
                : Colors.redAccent;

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

Widget iconeMoral(int moral) => Tooltip(
      message: 'Moral : $moral %',
      child: Icon(
        moral >= 70
            ? Icons.sentiment_very_satisfied
            : moral >= 45
                ? Icons.sentiment_neutral
                : Icons.sentiment_very_dissatisfied,
        size: 18,
        color: moral >= 70 ? Colors.greenAccent : moral >= 45 ? Colors.amber : Colors.redAccent,
      ),
    );

// De 0 à 5 étoiles, par demi-étoiles. Avec [max], les étoiles pâles montrent l'incertitude :
// le joueur vaut au moins [e] étoiles et au plus [max].
Widget etoiles(double e, {double? max, double taille = 13}) {
  IconData icone(double v, int i) => v >= i + 1 ? Icons.star : v >= i + 0.5 ? Icons.star_half : Icons.star_border;
  return Semantics(
    label: max == null || max == e ? '$e étoiles sur 5' : 'entre $e et $max étoiles sur 5',
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < 5; i++)
        Stack(children: [
          Icon(icone(max ?? e, i), size: taille, color: (max ?? e) > i ? const Color(0xFF8FA3B5) : Colors.white12),
          if (e > i) Icon(e >= i + 1 ? Icons.star : Icons.star_half, size: taille, color: Colors.amber),
        ]),
    ]),
  );
}

// Le niveau d'un joueur en étoiles ; [flou] : ce que les recruteurs ignorent encore.
Widget etoilesJoueur(num note, {int flou = 0, double taille = 13}) {
  if (flou == 0) return etoiles(etoilesNiveau(note), taille: taille);
  final e = (flou * 1.5).round();
  return etoiles(etoilesNiveau(note.round() - e), max: etoilesNiveau(note.round() + e), taille: taille);
}

// Écran de téléphone, debout (étroit) ou couché (bas).
bool ecranEtroit(BuildContext c) => MediaQuery.sizeOf(c).width < 700;
bool ecranBas(BuildContext c) => MediaQuery.sizeOf(c).height < 500;

// Un en-tête puis une liste. Sur téléphone, l'en-tête défile avec la liste pour lui laisser la place.
Widget enTeteEtListe(BuildContext c, List<Widget> haut, List<Widget> liste) =>
    ecranEtroit(c) || ecranBas(c)
        ? ListView(children: [...haut, ...liste])
        : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [...haut, Expanded(child: ListView(children: liste))]);

// Un libellé et son réglage : côte à côte, ou l'un sous l'autre sur un écran étroit.
Widget ligneReglage(BuildContext c, String nom, List<Widget> reglage) => ecranEtroit(c)
    ? Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(nom, style: const TextStyle(fontSize: 13, color: Colors.white70)),
          Row(children: reglage),
        ]),
      )
    : Row(children: [SizedBox(width: 120, child: Text(nom)), ...reglage]);

Widget pastille(int couleur, {double rayon = 7}) => Container(
      width: rayon * 2,
      height: rayon * 2,
      decoration: BoxDecoration(
        color: Color(couleur),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white38),
      ),
    );

// Bandeau de titre d'un panneau.
Widget titre(BuildContext context, String t) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: degradeBandeau,
      child: Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white)),
    );

Widget carte(List<Widget> enfants, {EdgeInsets padding = const EdgeInsets.all(8)}) => Card(
      child: Padding(
        padding: padding,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: enfants),
      ),
    );

String statutBlessure(Joueur j) => j.blessure == null
    ? ''
    : '${j.blessure!.info.nom} (${pluriel(j.blessure!.semaines, 'semaine')})';
