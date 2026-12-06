// Le tableau de joueurs : une ligne par joueur, des colonnes serrées, un tri en touchant un titre.
// Les colonnes les moins importantes disparaissent quand l'écran est étroit.
import 'package:flutter/material.dart';
import '../modele/joueur.dart';
import '../theme.dart';
import 'commun.dart';

class Colonne<T> {
  final String titre, aide;
  final double largeur;
  final int priorite; // 0 = toujours visible
  final Widget Function(T) cellule;
  final Comparable Function(T)? cle;
  final bool decroissant; // premier tri : du plus grand au plus petit
  final bool souple; // prend la place restante (le nom)
  const Colonne(this.titre, this.aide, this.largeur, this.priorite, this.cellule,
      {this.cle, this.decroissant = true, this.souple = false});
}

class TriTableau {
  String? titre;
  bool decroissant = true;
}

Widget texteCellule(String t, {Color? couleur, bool gras = false, TextAlign align = TextAlign.center}) => Text(t,
    textAlign: align,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(fontSize: 14, color: couleur, fontWeight: gras ? FontWeight.bold : null));

const _couleurPoste = {
  Poste.gb: Color(0xFFB8860B), Poste.aig: Color(0xFF2E7D32), Poste.aid: Color(0xFF2E7D32),
  Poste.arg: Color(0xFFB23A2E), Poste.ard: Color(0xFFB23A2E), Poste.dc: Color(0xFF7B3FA0),
  Poste.piv: Color(0xFF1F6FB2), Poste.def: Color(0xFF546E7A),
};

Widget etiquettePoste(Poste p) => Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(vertical: 1),
      color: _couleurPoste[p],
      child: Text(abrPoste[p]!,
          textAlign: TextAlign.center,
          maxLines: 1,
          softWrap: false,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
    );

Color couleurPourcent(int v) => v >= 75
    ? Colors.greenAccent
    : v >= 55
        ? Colors.yellowAccent
        : Colors.deepOrangeAccent;

Widget celluleMoyenne(double n, bool joue) => texteCellule(joue ? n.toStringAsFixed(1) : '-',
    gras: joue,
    couleur: !joue ? Colors.white38 : n >= 7 ? Colors.greenAccent : n >= 5.5 ? Colors.white : Colors.orangeAccent);

// [largeur] : la place disponible. Rend l'en-tête puis les lignes.
(Widget, List<Widget>) tableau<T>({
  required double largeur,
  required List<Colonne<T>> colonnes,
  required List<T> lignes,
  required TriTableau tri,
  required VoidCallback maj,
  required void Function(T) toucher,
}) {
  final vues = [...colonnes];
  double total() => vues.fold(8.0, (s, c) => s + c.largeur);
  while (total() > largeur && vues.any((c) => c.priorite > 0)) {
    vues.remove(vues.reduce((a, b) => b.priorite >= a.priorite ? b : a));
  }
  final triees = [...lignes];
  final par = colonnes.where((c) => c.titre == tri.titre && c.cle != null).firstOrNull;
  if (par != null) {
    triees.sort((a, b) => (tri.decroissant ? -1 : 1) * par.cle!(a).compareTo(par.cle!(b)));
  }
  Widget place(Colonne<T> c, Widget w) =>
      c.souple ? Expanded(flex: c.largeur.round(), child: w) : SizedBox(width: c.largeur, child: w);

  final entete = Container(
    height: 30,
    decoration: degradeBandeau,
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Row(children: [
      for (final c in vues)
        place(
          c,
          Tooltip(
            message: c.aide,
            child: InkWell(
              onTap: c.cle == null
                  ? null
                  : () {
                      tri.decroissant = tri.titre == c.titre ? !tri.decroissant : c.decroissant;
                      tri.titre = c.titre;
                      maj();
                    },
              child: SizedBox(
                height: 30,
                child: Align(
                  alignment: c.souple ? Alignment.centerLeft : Alignment.center,
                  child: Text(c.titre,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: c.titre == tri.titre ? Colors.amber : Colors.white)),
                ),
              ),
            ),
          ),
        ),
    ]),
  );
  return (
    Material(type: MaterialType.transparency, child: entete),
    [
      for (final (i, x) in triees.indexed)
        Material(
          color: i.isEven ? ligneA : ligneB,
          child: InkWell(
            onTap: () => toucher(x),
            child: Container(
              constraints: const BoxConstraints(minHeight: 30),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(children: [for (final c in vues) place(c, c.cellule(x))]),
            ),
          ),
        ),
    ],
  );
}

Widget celluleForme(int forme, {bool barre = true}) => Row(children: [
      if (barre)
        Expanded(
          child: LinearProgressIndicator(
              value: forme / 100, color: couleurPourcent(forme), backgroundColor: Colors.black38, minHeight: 8),
        ),
      SizedBox(
          width: 40,
          child: texteCellule('$forme%', couleur: couleurPourcent(forme))),
    ]);

(String, Color) etatJoueur(Joueur j) => j.blessure != null
    ? ('Blessé ${j.blessure!.semaines} sem.', Colors.redAccent)
    : j.reserve
        ? ('Réserve', Colors.white54)
        : j.aVendre
            ? ('À vendre', Colors.amber)
            : j.forme < 55
                ? ('Fatigué', Colors.orangeAccent)
                : ('Apte', Colors.greenAccent);

// Les colonnes de l'effectif.
List<Colonne<Joueur>> colonnesEffectif(
        {required Set<Joueur> titulaires, required Set<Joueur> feuille, int? capitaine, required bool large}) =>
    [
      Colonne('', 'Coche : titulaire ; rond : sur la feuille de match', 20, 1, (j) => Icon(
          titulaires.contains(j) ? Icons.check_circle : feuille.contains(j) ? Icons.radio_button_unchecked : Icons.remove,
          size: 14, color: titulaires.contains(j) ? Colors.greenAccent : Colors.white38)),
      Colonne('N°', 'Numéro', 28, 7, (j) => texteCellule('${j.numero}', couleur: Colors.white70), cle: (j) => j.numero, decroissant: false),
      Colonne('Poste', 'Poste', 42, 0, (j) => etiquettePoste(j.poste), cle: (j) => j.poste.index, decroissant: false),
      Colonne('Nom', 'Nom du joueur', 130, 0, (j) => Row(children: [
            const SizedBox(width: 4),
            Flexible(child: texteCellule(j.complet, gras: true, align: TextAlign.left)),
            if (capitaine == j.id) const Text(' (C)', style: TextStyle(fontSize: 12, color: Colors.amber)),
            if (j.blessure != null) const Icon(Icons.healing, size: 14, color: Colors.redAccent),
          ]), cle: (j) => j.nom, decroissant: false, souple: true),
      Colonne('Âge', 'Âge', 32, 4, (j) => texteCellule('${j.age}'), cle: (j) => j.age, decroissant: false),
      Colonne('Niv.', 'Niveau du joueur, sur 20', 34, 0,
          (j) => texteCellule('${j.noteEntiere}', gras: true, couleur: couleurValeur(j.noteEntiere)), cle: (j) => j.note),
      Colonne('Forme', 'État de forme', large ? 92 : 44, 0, (j) => celluleForme(j.forme, barre: large), cle: (j) => j.forme),
      Colonne('Moral', 'Moral', 40, 0, (j) => Center(child: iconeMoral(j.moral)), cle: (j) => j.moral),
      Colonne('Moy.', 'Note moyenne des matchs de la saison, sur 10', 38, 0, (j) => celluleMoyenne(j.noteMoyenne, j.matchs > 0),
          cle: (j) => j.noteMoyenne),
      Colonne('M', 'Matchs joués', 28, 5, (j) => texteCellule('${j.matchs}'), cle: (j) => j.matchs),
      Colonne('Buts', 'Buts (arrêts pour un gardien)', 40, 3,
          (j) => texteCellule('${j.poste == Poste.gb ? j.arrets : j.buts}'), cle: (j) => j.poste == Poste.gb ? j.arrets : j.buts),
      Colonne('État', 'Disponibilité', 100, 6, (j) {
        final (t, c) = etatJoueur(j);
        return texteCellule(t, couleur: c);
      }),
      Colonne('Nat.', 'Nationalité', 42, 9, (j) => texteCellule(j.nation, couleur: Colors.white70), cle: (j) => j.nation, decroissant: false),
      Colonne('Salaire', 'Salaire mensuel', 76, 8, (j) => texteCellule(j.salaire == 0 ? 'Amateur' : euros(j.salaire), couleur: Colors.white70),
          cle: (j) => j.salaire),
    ];
