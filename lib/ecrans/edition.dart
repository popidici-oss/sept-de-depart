// Mode édition : modifier n'importe quel joueur, ou créer ses copains dans son équipe.
import 'package:flutter/material.dart';
import '../modele/joueur.dart';
import 'commun.dart';

class EditionJoueur extends StatefulWidget {
  final Joueur j;
  final bool nouveau;
  const EditionJoueur(this.j, {super.key, this.nouveau = false});
  @override
  State<EditionJoueur> createState() => _EditionJoueurState();
}

class _EditionJoueurState extends State<EditionJoueur> {
  Joueur get j => widget.j;
  late final _prenom = TextEditingController(text: j.prenom);
  late final _nom = TextEditingController(text: j.nom);

  @override
  Widget build(BuildContext context) {
    Widget curseur(String label, int v, int mini, int maxi, ValueChanged<int> f, {Widget? affichage}) => Row(children: [
          SizedBox(width: ecranEtroit(context) ? 115 : 170, child: Text(label, style: const TextStyle(fontSize: 13))),
          Expanded(
            child: Slider(
              value: v.toDouble().clamp(mini.toDouble(), maxi.toDouble()),
              min: mini.toDouble(),
              max: maxi.toDouble(),
              divisions: maxi - mini,
              onChanged: (x) => setState(() => f(x.round())),
            ),
          ),
          affichage ?? SizedBox(width: 40, child: Text('$v', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.bold))),
        ]);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.nouveau ? 'Mode édition : nouveau joueur' : 'Mode édition : ${j.complet}'),
        actions: [
          TextButton.icon(
            onPressed: () {
              j.prenom = _prenom.text.trim().isEmpty ? j.prenom : _prenom.text.trim();
              j.nom = _nom.text.trim().isEmpty ? j.nom : _nom.text.trim();
              Navigator.pop(context, true);
            },
            icon: const Icon(Icons.check),
            label: const Text('Enregistrer'),
          ),
        ],
      ),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(14), children: [
        carte([
          titre(context, 'Identité'),
          Wrap(spacing: 16, runSpacing: 8, children: [
            SizedBox(width: 220, child: TextField(controller: _prenom, decoration: const InputDecoration(labelText: 'Prénom'))),
            SizedBox(width: 220, child: TextField(controller: _nom, decoration: const InputDecoration(labelText: 'Nom'))),
            DropdownButton<Poste>(
              value: j.poste,
              items: [for (final p in ordrePostes) DropdownMenuItem(value: p, child: Text(nomPoste[p]!))],
              onChanged: (p) => setState(() => j.poste = p!),
            ),
            DropdownButton<String>(
              value: j.nation,
              items: [for (final e in nations.entries) DropdownMenuItem(value: e.key, child: Text(e.value.$1))],
              onChanged: (n) => setState(() => j.nation = n!),
            ),
            DropdownButton<Personnalite>(
              value: j.perso,
              items: [for (final p in Personnalite.values) DropdownMenuItem(value: p, child: Text(infoPerso[p]!.nom))],
              onChanged: (p) => setState(() => j.perso = p!),
            ),
          ]),
          const SizedBox(height: 8),
          curseur('Numéro', j.numero, 1, 99, (v) => j.numero = v),
          curseur('Âge', j.age, 15, 45, (v) {
            final s = '${j.naissance}';
            j.naissance = j.naissance == 0 ? 0 : (int.parse(s.substring(0, 4)) + j.age - v) * 10000 + int.parse(s.substring(4));
            j.age = v;
          }),
          curseur('Taille (cm)', j.taille, 150, 215, (v) => j.taille = v),
          curseur('Poids (kg)', j.poids, 50, 140, (v) => j.poids = v),
        ]),
        for (final g in Groupe.values)
          carte([
            titre(context, nomGroupe[g]!),
            for (final a in Attr.values.where((a) => groupeDe(a) == g))
              curseur(nomAttr[a]!, j.v(a), 1, 20, (v) => j.a[a.index] = v),
          ]),
        carte([
          titre(context, 'Caché (normalement invisible)'),
          // Réglé par demi-étoiles (l'inverse de etoilesNiveau).
          curseur('Potentiel', (etoilesNiveau(j.potentiel) * 2).round(), 1, 10, (v) => j.potentiel = (5 + v * 1.3).round(),
              affichage: etoiles(etoilesNiveau(j.potentiel))),
          curseur('Capacité d\'apprentissage', j.apprentissage, 1, 20, (v) => j.apprentissage = v),
          curseur('Résistance aux blessures', j.robustesse, 1, 20, (v) => j.robustesse = v),
          const SizedBox(height: 6),
          Row(children: [
            const Text('Niveau à son poste : ', style: TextStyle(fontWeight: FontWeight.bold)),
            etoilesJoueur(j.note, taille: 16),
          ]),
        ]),
      ])),
    );
  }
}
