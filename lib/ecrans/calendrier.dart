// Le calendrier de la saison : une couleur et une étiquette par compétition.
import 'package:flutter/material.dart';
import '../modele/calendrier.dart';
import '../modele/dates.dart';
import '../modele/monde.dart';
import '../theme.dart';
import 'commun.dart';
import 'liens.dart';
import 'tableau.dart';

const _styles = {
  Competition.championnat: ('CHAMPIONNAT', Color(0xFF1F6FB2)),
  Competition.coupe: ('COUPE DE FRANCE', Color(0xFFB23A2E)),
  Competition.europe: ('EUROPE', Color(0xFF7B3FA0)),
};

Widget etiquetteCompetition(Competition c) => Container(
      width: 118,
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
      color: _styles[c]!.$2,
      child: Text(_styles[c]!.$1,
          textAlign: TextAlign.center,
          maxLines: 1,
          softWrap: false,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
    );

class Calendrier extends StatefulWidget {
  final Monde m;
  const Calendrier(this.m, {super.key});
  @override
  State<Calendrier> createState() => _CalendrierState();
}

class _CalendrierState extends State<Calendrier> {
  ScrollController? _defile;

  @override
  void dispose() {
    _defile?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.m, moi = m.monEquipe;
    final rencontres = monCalendrier(m);
    // Les trêves s'intercalent après les matchs de leur semaine.
    final matchs = <Object>[...rencontres];
    for (final t in trevesDe(m)) {
      final i = matchs.indexWhere((x) => x is MatchCalendrier && x.semaine > t.apres);
      matchs.insert(i < 0 ? matchs.length : i, t);
    }
    final etroit = ecranEtroit(context);
    final hauteur = etroit ? 54.0 : 34.0;
    final prochain = matchs.indexWhere((x) => x is MatchCalendrier && (x.r == null || !x.r!.jouee));
    // On ouvre sur le prochain match, avec les deux derniers résultats au-dessus.
    _defile ??= ScrollController(initialScrollOffset: prochain > 2 ? (prochain - 2) * hauteur : 0);

    Widget ligne(int i) {
      final x = matchs[i];
      if (x is Treve) {
        return Container(
          color: const Color(0xFF24452F),
          alignment: Alignment.center,
          child: texteCellule('${x.nom} : ${x.semaines} semaines sans match', gras: true),
        );
      }
      x as MatchCalendrier;
      final r = x.r;
      final domicile = r?.dom == moi;
      final adv = r == null ? 'Adversaire à tirer au sort' : m.nomEquipe(domicile ? r.ext : r.dom);
      final lieu = r == null ? '' : domicile ? 'Dom.' : 'Ext.';
      Widget fin = const SizedBox(width: 92);
      if (r != null && r.jouee) {
        final pour = domicile ? r.bd! : r.be!, contre = domicile ? r.be! : r.bd!;
        final (t, coul) = pour > contre || x.gagne == true
            ? ('V', Colors.green)
            : pour < contre || x.gagne == false
                ? ('D', Colors.red)
                : ('N', Colors.grey);
        fin = SizedBox(
          width: 92,
          child: Row(children: [
            Expanded(child: texteCellule('$pour - $contre', gras: true)),
            Container(
                width: 24, height: 22, alignment: Alignment.center, color: coul, child: texteCellule(t, gras: true, couleur: Colors.white)),
          ]),
        );
      } else if (i == prochain) {
        fin = SizedBox(width: 92, child: texteCellule('Prochain', gras: true, couleur: Colors.amber));
      }
      final texteNom = texteCellule(adv, gras: r != null, couleur: r == null ? Colors.white60 : null, align: TextAlign.left);
      final nom = r == null ? texteNom : Lien.equipe(context, m, domicile ? r.ext : r.dom, texteNom);
      final jour = dateCourte(dateCoupe(m, x.semaine, x.competition));
      final tour = texteCellule(etroit ? '$jour · ${x.tour.replaceFirst('Journée ', 'J')}' : x.tour, couleur: Colors.white70, align: TextAlign.left);
      return Container(
        decoration: BoxDecoration(
          color: i == prochain ? const Color(0xFF3D3A1C) : i.isEven ? ligneA : ligneB,
          border: Border(left: BorderSide(width: 6, color: _styles[x.competition]!.$2)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(children: [
          if (!etroit) ...[
            SizedBox(width: 92, child: texteCellule(jour, align: TextAlign.left)),
            etiquetteCompetition(x.competition),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: tour),
            SizedBox(width: 40, child: texteCellule(lieu)),
            const SizedBox(width: 6),
            Expanded(flex: 3, child: nom),
          ] else
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [etiquetteCompetition(x.competition), const SizedBox(width: 6), Expanded(child: tour)]),
                const SizedBox(height: 3),
                Row(children: [if (lieu.isNotEmpty) texteCellule('$lieu  ', couleur: Colors.white70), Expanded(child: nom)]),
              ]),
            ),
          fin,
        ]),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      titre(context, 'Saison ${m.saison}-${m.saison + 1} · ${m.divisionDe(moi).nom}'),
      Expanded(
        child: ListView.builder(
            controller: _defile, itemExtent: hauteur, itemCount: matchs.length, itemBuilder: (_, i) => ligne(i)),
      ),
    ]);
  }
}
