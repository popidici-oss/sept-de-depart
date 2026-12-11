// Fiche d'un club : sa division, son classement, ses matchs et son effectif.
import 'package:flutter/material.dart';
import '../etat.dart';
import '../modele/cellule.dart';
import '../modele/jeunes.dart';
import '../modele/joueur.dart';
import '../modele/monde.dart';
import '../modele/transferts.dart';
import '../modele/vie.dart';
import '../orientation.dart';
import 'commun.dart';
import 'liens.dart';
import 'tableau.dart';

class FicheClub extends StatefulWidget {
  final int club;
  final bool consultation; // ouverte pendant un match
  const FicheClub(this.club, {super.key, this.consultation = false});
  @override
  State<FicheClub> createState() => _FicheClubState();
}

class _FicheClubState extends State<FicheClub> {
  final _tri = TriTableau();
  Monde get m => Jeu.monde!;

  // Mode édition : changer le nom d'un club (le sien ou un autre). Le nom est gardé dans la sauvegarde.
  Future<void> _renommer(Club c) async {
    final champ = TextEditingController(text: c.nom);
    final nom = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nom du club'),
        content: TextField(controller: champ, autofocus: true, maxLength: 60, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, champ.text.trim()), child: const Text('Renommer')),
        ],
      ),
    );
    champ.dispose();
    if (nom == null || nom.isEmpty || nom == c.nom) return;
    setState(() => c.nom = nom);
    Jeu.change.value++;
    await Jeu.sauver();
  }

  @override
  Widget build(BuildContext context) {
    final c = m.clubs[widget.club];
    final e1 = m.equipes.indexWhere((e) => e.club == c.idx && e.numero == 1);
    final enJeu = e1 >= 0 && m.place.containsKey(e1);
    final connu = clubConnu(m, c), moi = c.idx == m.moi;
    final eff = effectifVisible(m, c).where((j) => joueurConnu(m, j, c)).toList();
    final reserves = [for (var e = 0; e < m.equipes.length; e++) if (m.equipes[e].club == c.idx && m.equipes[e].numero > 1 && m.place.containsKey(e)) e]
      ..sort((a, b) => m.equipes[a].numero - m.equipes[b].numero);
    final jeunes = [...jeunesDe(m, c)]..sort((a, b) => b.age - a.age);
    Widget info(String t, String v) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: const TextStyle(fontSize: 11, color: Colors.white54)),
          Text(v, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        ]);
    final matchs = enJeu ? [for (final j in m.pouleDe(e1).journees) ...j.where((r) => r.concerne(e1))] : <Rencontre>[];
    final joues = matchs.where((r) => r.jouee).toList();
    final prochain = matchs.where((r) => !r.jouee).firstOrNull;
    final rang = enJeu ? m.classement(m.pouleDe(e1)).indexWhere((l) => l.equipe == e1) + 1 : 0;

    Widget rencontre(Rencontre r) {
      final dom = r.dom == e1, adv = dom ? r.ext : r.dom;
      final pour = dom ? r.bd : r.be, contre = dom ? r.be : r.bd;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          SizedBox(width: 42, child: Text(dom ? 'Dom.' : 'Ext.', style: const TextStyle(color: Colors.white70))),
          Expanded(
              child: Lien(() => ouvrirClub(context, m.equipes[adv].club, consultation: widget.consultation),
                  Text(m.nomEquipe(adv), maxLines: 1, overflow: TextOverflow.ellipsis))),
          Text(r.jouee ? '$pour - $contre' : 'Prochain match',
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: !r.jouee ? Colors.amber : pour! > contre! ? Colors.greenAccent : pour < contre ? Colors.redAccent : null)),
        ]),
      );
    }

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: ecranBas(context) ? 38 : null,
        title: Row(children: [
          pastille(couleurClub(c), rayon: 8),
          const SizedBox(width: 10),
          Flexible(child: Text(c.nom, overflow: TextOverflow.ellipsis)),
        ]),
        actions: [
          if (m.modeEdition)
            IconButton(tooltip: 'Renommer le club (mode édition)', icon: const Icon(Icons.edit), onPressed: () => _renommer(c)),
          const BoutonRotation(),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(builder: (context, bc) {
          final (entete, lignes) = tableau<Joueur>(
            largeur: bc.maxWidth - 8,
            tri: _tri,
            maj: () => setState(() {}),
            lignes: [...eff]..sort((a, b) => a.poste != b.poste ? a.poste.index - b.poste.index : b.note.compareTo(a.note)),
            toucher: (j) async {
              await ouvrirJoueur(context, j, consultation: widget.consultation);
              if (mounted) setState(() {});
            },
            colonnes: [
              Colonne('Poste', 'Poste', 42, 0, (j) => etiquettePoste(j.poste), cle: (j) => j.poste.index, decroissant: false),
              Colonne('Nom', 'Nom du joueur', 130, 0,
                  (j) => Padding(padding: const EdgeInsets.only(left: 4), child: texteCellule(j.complet, gras: true, align: TextAlign.left)),
                  cle: (j) => j.nom, decroissant: false, souple: true),
              Colonne('Âge', 'Âge', 32, 0, (j) => texteCellule('${j.age}'), cle: (j) => j.age, decroissant: false),
              Colonne('Niveau', 'Niveau estimé. $legendeEtoiles', 70, 0,
                  (j) => Center(child: etoilesJoueur(j.note, flou: flou(m, j), taille: 12.5)), cle: (j) => j.noteEntiere),
              Colonne('Moy.', 'Note moyenne des matchs de la saison', 38, 1, (j) => celluleMoyenne(j.noteMoyenne, j.matchs > 0),
                  cle: (j) => j.noteMoyenne),
              Colonne('M', 'Matchs joués', 28, 3, (j) => texteCellule('${j.matchs}'), cle: (j) => j.matchs),
              Colonne('Buts', 'Buts de la saison', 40, 2, (j) => texteCellule('${j.buts}'), cle: (j) => j.buts),
            ],
          );
          return ListView(padding: const EdgeInsets.all(4), children: [
            carte([
              Wrap(spacing: 22, runSpacing: 8, children: [
                if (enJeu) info('Division', m.divisionDe(e1).nom),
                if (enJeu) info('Secteur', m.nomZone(m.divisionDe(e1))),
                if (enJeu && joues.isNotEmpty) info('Classement', rang == 1 ? '1er' : '${rang}e'),
                if (c.ville != null) info('Ville', c.ville!),
                info('Distance', '${distanceKm(c.lat, c.lon, m.monClub.lat, m.monClub.lon).round()} km'),
                info('Réputation', '${c.reputation}/100'),
              ]),
            ]),
            if (joues.isNotEmpty || prochain != null)
              carte([
                titre(context, 'Championnat : derniers matchs'),
                for (final r in joues.reversed.take(5).toList().reversed) rencontre(r),
                if (prochain != null) rencontre(prochain),
              ]),
            if (!connu)
              const Padding(
                padding: EdgeInsets.all(6),
                child: Text('Tu connais mal ce club : seuls les joueurs repérés par tes recruteurs apparaissent.', style: TextStyle(color: Colors.white70)),
              ),
            entete,
            ...lignes,
            carte([
              titre(context, 'Réserves'),
              for (final e in reserves) Text('${m.nomEquipe(e)} : ${m.divisionDe(e).nom}'),
              if (reserves.isEmpty) const Text('Pas d\'équipe 2 : la réserve, ce sont les -18 ans.'),
            ]),
            carte([
              titre(context, 'Équipe -18 ans'),
              if (moi) Text('À partir de 16 ans, un jeune peut monter en équipe première : encore ${monteesParSaison - m.monteesJeunes} cette saison.', style: const TextStyle(fontSize: 12, color: Colors.white70)),
              for (final j in jeunes)
                Row(children: [
                  SizedBox(width: 42, child: etiquettePoste(j.poste)),
                  const SizedBox(width: 4),
                  Expanded(
                      child: Lien(() => ouvrirJoueur(context, j, consultation: moi || widget.consultation),
                          Text('${j.complet}, ${j.age} ans', maxLines: 1, overflow: TextOverflow.ellipsis))),
                  if (connu || joueurConnu(m, j, c)) etoilesJoueur(j.note, flou: flou(m, j), taille: 12),
                  if (moi && j.age >= 16 && !widget.consultation)
                    TextButton(
                      onPressed: () async {
                        final refus = faireMonter(m, j);
                        setState(() {});
                        Jeu.change.value++;
                        Jeu.sauver();
                        if (refus != null) await information(context, 'Impossible', refus);
                      },
                      child: const Text('Faire monter'),
                    ),
                ]),
            ]),
            if (c.palmares.isNotEmpty) carte([titre(context, 'Palmarès'), for (final p in c.palmares) Text(p)]),
          ]);
        }),
      ),
    );
  }
}
