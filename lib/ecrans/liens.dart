// Les noms de joueurs et de clubs se touchent : ils ouvrent la fiche du joueur ou du club.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../etat.dart';
import '../modele/joueur.dart';
import '../modele/monde.dart';
import 'fiche_club.dart';
import 'fiche_joueur.dart';

const couleurLien = Color(0xFF8EC5FF);

// [consultation] : pendant un match, on regarde la fiche sans rien y changer.
Future<void> ouvrirJoueur(BuildContext context, Joueur j, {bool consultation = false}) async {
  await Navigator.push(context, MaterialPageRoute(builder: (_) => FicheJoueur(j, consultation: consultation)));
  if (consultation) return;
  await Jeu.sauver();
  Jeu.change.value++;
}

Future<void> ouvrirClub(BuildContext context, int club, {bool consultation = false}) async {
  await Navigator.push(context, MaterialPageRoute(builder: (_) => FicheClub(club, consultation: consultation)));
  if (!consultation) Jeu.change.value++;
}

// Rend un nom touchable, où qu'il soit affiché.
class Lien extends StatelessWidget {
  final VoidCallback toucher;
  final Widget child;
  const Lien(this.toucher, this.child, {super.key});
  Lien.equipe(BuildContext c, Monde m, int e, Widget child, {Key? key}) : this(() => ouvrirClub(c, m.equipes[e].club), child, key: key);
  @override
  Widget build(BuildContext context) => InkWell(onTap: toucher, child: child);
}

// ------------------------------------------------------------------ noms dans un texte

final _mot = RegExp(r'[^\s,.;:!?()«»]+');
final _lettre = RegExp(r'[\p{L}\p{N}]', unicode: true);

// Les noms connus, rangés par premier mot. Refait quand la semaine ou les effectifs changent.
Map<String, List<(String, Object)>> _index = {};
Object? _cle;

void _ranger(Map<String, List<(String, Object)>> ou, String nom, Object cible) {
  final p = _mot.firstMatch(nom)?.group(0);
  if (p != null) (ou[p] ??= []).add((nom, cible));
}

Map<String, List<(String, Object)>> _noms(Monde m) {
  final cle = (m, m.saison, m.semaine, m.moi, m.libres.length, m.clubs.fold(0, (s, c) => s + (c.effectif?.length ?? 0)));
  if (cle == _cle) return _index;
  _cle = cle;
  _index = {};
  for (final c in m.clubs) {
    _ranger(_index, c.nom, c);
    for (final j in c.effectif ?? const <Joueur>[]) {
      _ranger(_index, j.complet, j);
    }
  }
  for (final j in m.libres) {
    _ranger(_index, j.complet, j);
  }
  return _index;
}

// Découpe [texte] : chaque morceau, et le joueur ou le club qu'il désigne (null : texte simple).
List<(String, Object?)> decouperNoms(Monde? m, String texte, {Iterable<Joueur> joueurs = const []}) {
  final proches = <String, List<(String, Object)>>{};
  for (final j in joueurs) {
    _ranger(proches, j.complet, j);
    _ranger(proches, j.court, j);
  }
  final connus = m == null ? const <String, List<(String, Object)>>{} : _noms(m);
  final res = <(String, Object?)>[];
  var debut = 0, i = 0;
  while (i < texte.length) {
    final mot = _mot.matchAsPrefix(texte, i);
    if (mot == null) {
      i++;
      continue;
    }
    // D'abord les joueurs du match, puis le plus long nom connu.
    String? nom;
    var cibles = <Object>[];
    for (final source in [proches, connus]) {
      // Aussi après une apostrophe : « l'équipe d'Arthur… »
      for (final (n, c) in source[mot.group(0)] ?? const <(String, Object)>[]) {
        if (!texte.startsWith(n, i)) continue;
        final fin = i + n.length;
        if (fin < texte.length && _lettre.hasMatch(texte[fin])) continue;
        if (nom == null || n.length > nom.length) {
          nom = n;
          cibles = [c];
        } else if (n == nom && !cibles.contains(c)) {
          cibles.add(c);
        }
      }
      if (nom != null) break;
    }
    if (nom == null) {
      final a = mot.group(0)!.indexOf(RegExp("['’]"));
      i = a >= 0 ? i + a + 1 : mot.end;
      continue;
    }
    final cible = cibles.length == 1 ? cibles.first : _homonyme(m, cibles);
    if (cible != null) {
      if (i > debut) res.add((texte.substring(debut, i), null));
      res.add((nom, cible));
      debut = i + nom.length;
    }
    i += nom.length;
  }
  if (debut < texte.length) res.add((texte.substring(debut), null));
  return res;
}

// Plusieurs personnes ou clubs portent ce nom : celui de mon club ou de ma poule, sinon aucun lien.
Object? _homonyme(Monde? m, List<Object> l) {
  if (m == null) return null;
  final ici = {if (m.place.containsKey(m.monEquipe)) for (final e in m.pouleDe(m.monEquipe).equipes) m.clubs[m.equipes[e].club]};
  for (final groupe in [{m.monClub}, ici]) {
    final t = l.where((x) => groupe.any((c) => c == x || (c.effectif?.contains(x) ?? false))).toList();
    if (t.length == 1) return t.first;
    if (t.length > 1) return null;
  }
  return null;
}

// Un texte dont les noms de joueurs et de clubs se touchent.
class TexteLie extends StatefulWidget {
  final String texte;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final Iterable<Joueur> joueurs; // reconnus aussi par leur nom court (« J. Dupont »)
  final bool consultation;
  final bool colore;
  const TexteLie(this.texte,
      {super.key, this.style, this.textAlign, this.maxLines, this.overflow, this.joueurs = const [], this.consultation = false, this.colore = true});
  @override
  State<TexteLie> createState() => _TexteLieState();
}

class _TexteLieState extends State<TexteLie> {
  // Les liens ne sont refaits que si le texte change : en match, l'écran se redessine sans arrêt.
  final _gestes = <TapGestureRecognizer>[];
  List<InlineSpan> _morceaux = [];

  void _preparer() {
    _vider();
    _morceaux = [
      for (final (t, cible) in decouperNoms(Jeu.monde, widget.texte, joueurs: widget.joueurs))
        if (cible == null)
          TextSpan(text: t)
        else
          TextSpan(
            text: t,
            style: widget.colore ? const TextStyle(color: couleurLien) : null,
            recognizer: () {
              final g = TapGestureRecognizer()
                ..onTap = () => cible is Joueur
                    ? ouvrirJoueur(context, cible, consultation: widget.consultation)
                    : ouvrirClub(context, (cible as Club).idx, consultation: widget.consultation);
              _gestes.add(g);
              return g;
            }(),
          ),
    ];
  }

  void _vider() {
    for (final g in _gestes) {
      g.dispose();
    }
    _gestes.clear();
  }

  @override
  void initState() {
    super.initState();
    _preparer();
  }

  @override
  void didUpdateWidget(TexteLie ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.texte != widget.texte) _preparer();
  }

  @override
  void dispose() {
    _vider();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text.rich(TextSpan(children: _morceaux),
      style: widget.style, textAlign: widget.textAlign, maxLines: widget.maxLines, overflow: widget.overflow);
}
