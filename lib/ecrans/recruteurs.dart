// La cellule de recrutement, dans l'onglet Recrutement : qui est où, l'envoyer, embaucher.
import 'dart:math';
import 'package:flutter/material.dart';
import '../etat.dart';
import '../modele/cellule.dart';
import '../modele/monde.dart';
import 'commun.dart';

const _petit = TextStyle(fontSize: 12, color: Colors.white70);

class PanneauRecruteurs extends StatefulWidget {
  final VoidCallback maj;
  const PanneauRecruteurs(this.maj, {super.key});
  @override
  State<PanneauRecruteurs> createState() => _PanneauRecruteursState();
}

class _PanneauRecruteursState extends State<PanneauRecruteurs> {
  Monde get m => Jeu.monde!;
  Cellule get c => m.cellule;

  void _fait() {
    setState(() {});
    widget.maj();
    Jeu.sauver();
  }

  String _etat(Agent a) => a.libre
      ? 'Disponible'
      : a.restantes > 0
          ? 'Observe : ${nomZoneRecrutement(m, a.zone!)}, encore ${pluriel(a.restantes, 'semaine')}'
          : 'Rédige son rapport (${a.donnees} joueurs vus), encore ${pluriel(a.rapport, 'semaine')}';

  Future<void> _envoyer(Agent a, {String? zone}) async {
    final niv = m.niveauClub(m.moi), zones = zonesPossibles(m);
    var z = zone != null && zones.contains(zone) ? zone : zones.first, n = dureeMax(niv);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, maj) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          scrollable: true,
          title: Text('Envoyer ${a.nom}', style: Theme.of(ctx).textTheme.titleLarge),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            DropdownButton<String>(
              value: z,
              isExpanded: true,
              items: [for (final x in zones) DropdownMenuItem(value: x, child: Text(nomZoneRecrutement(m, x), overflow: TextOverflow.ellipsis))],
              onChanged: (x) => maj(() => z = x!),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 6, children: [
              for (var k = 1; k <= dureeMax(niv); k++)
                ChoiceChip(label: Text(pluriel(k, 'semaine')), selected: n == k, onSelected: (_) => maj(() => n = k)),
            ]),
            const SizedBox(height: 8),
            Text('Frais : ${euros(fraisSemaine(niv, z) * n)} (le club a ${euros(m.monClub.solde)})'),
            Text(niv > 5 ? 'L\'étranger s\'ouvre en Nationale 3.' : niv > 2 ? 'Le monde entier s\'ouvre en Division 2.' : '', style: _petit),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Envoyer')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final refus = partirEnMission(m, a, z, n);
    if (refus != null) await information(context, 'Impossible', refus);
    _fait();
  }

  Future<void> _embaucher(bool analyste) async {
    final niv = m.niveauClub(m.moi);
    final a = await showDialog<Agent>(
      context: context,
      builder: (ctx) => SimpleDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        title: Text(analyste ? 'Choisir un analyste' : 'Choisir un recruteur', style: Theme.of(ctx).textTheme.titleLarge),
        children: [
          for (final x in candidatsCellule(m, analyste: analyste))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, x),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${x.nom}, ${x.age} ans · ${salaireAgent(x, niv) == 0 ? 'bénévole' : '${euros(salaireAgent(x, niv))} par mois'}',
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
                _qualites(x, analyste),
              ]),
            ),
        ],
      ),
    );
    if (a == null) return;
    analyste ? c.analyste = a : c.recruteurs.add(a);
    _fait();
  }

  Widget _qualites(Agent a, bool analyste) => Text(
      analyste ? 'Vitesse ${a.redaction} · Justesse ${a.oeil}' : 'Œil ${a.oeil} · Jeunes ${a.jeunes} · Réseau ${a.reseau} · Rapports ${a.redaction}',
      style: _petit);

  @override
  Widget build(BuildContext context) {
    final niv = m.niveauClub(m.moi), maxi = maxRecruteurs(niv), an = c.analyste;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Recruteurs : ${c.recruteurs.length} sur $maxi${maxi < 5 ? ' (jusqu\'à 5 en montant)' : ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
      for (final a in c.recruteurs) ...[
        const SizedBox(height: 6),
        Text('${a.nom} · ${_etat(a)}', style: TextStyle(color: a.libre ? Colors.greenAccent : null)),
        _qualites(a, false),
        Wrap(spacing: 6, children: [
          if (a.libre) FilledButton(onPressed: () => _envoyer(a), child: const Text('Envoyer')),
          if (a.libre && a.derniere != null)
            OutlinedButton(onPressed: () => _envoyer(a, zone: a.derniere), child: Text('Renouveler : ${nomZoneRecrutement(m, a.derniere!)}')),
          if (a.libre)
            TextButton(
                onPressed: () async {
                  if (await confirmer(context, 'Se séparer de ${a.nom} ?', 'Il quittera le club.', 'Oui')) {
                    c.recruteurs.remove(a);
                    _fait();
                  }
                },
                child: const Text('Se séparer')),
        ]),
      ],
      if (c.recruteurs.length < maxi) OutlinedButton(onPressed: () => _embaucher(false), child: const Text('Ajouter un recruteur')),
      if (niv <= 2) ...[
        const SizedBox(height: 8),
        Text(an == null
            ? 'Analyste : personne. Il rédige les rapports à la place des recruteurs, qui repartent aussitôt.'
            : 'Analyste : ${an.nom} · ${c.dossiers.isEmpty ? 'aucun rapport en attente' : '${nomZoneRecrutement(m, c.dossiers.first.zone)} en cours, ${max(0, c.dossiers.length - 1)} en attente'}'),
        if (an != null) _qualites(an, true),
        an == null
            ? OutlinedButton(onPressed: () => _embaucher(true), child: const Text('Embaucher un analyste'))
            : TextButton(
                onPressed: () {
                  c.analyste = null;
                  _fait();
                },
                child: const Text('Se séparer de l\'analyste')),
      ],
    ]);
  }
}
