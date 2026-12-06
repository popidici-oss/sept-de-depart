import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'moteur.dart';
import 'saison.dart';
import 'bureau.dart';

void main() => runApp(const Appli());

class Appli extends StatelessWidget {
  const Appli({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Sept de départ',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          colorSchemeSeed: const Color(0xFF2E7D32),
          useMaterial3: true,
        ),
        home: const Accueil(),
      );
}

Widget etoiles(int niveau, {double taille = 16}) {
  final n = ((niveau - 8) / 1.4).clamp(1, 5).round();
  return Row(mainAxisSize: MainAxisSize.min, children: [
    for (var i = 0; i < 5; i++)
      Icon(i < n ? Icons.star : Icons.star_border, size: taille, color: Colors.amber),
  ]);
}

// ------------------------------------------------------------------ écran d'accueil

class Accueil extends StatefulWidget {
  const Accueil({super.key});
  @override
  State<Accueil> createState() => _AccueilState();
}

class _AccueilState extends State<Accueil> {
  Saison? sauvegarde;

  @override
  void initState() {
    super.initState();
    sauvegarde = Saison.charger();
    // Pour les essais : SEPT_ESSAI ouvre directement la partie en cours.
    final essai = Platform.environment['SEPT_ESSAI'];
    if (essai != null && sauvegarde != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _ouvrir(sauvegarde!));
    }
  }

  void _ouvrir(Saison s) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => Bureau(s)));
    setState(() => sauvegarde = Saison.charger());
  }

  void _nouvelle() async {
    if (sauvegarde != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Nouvelle partie ?'),
          content: const Text('La partie en cours sera effacée.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Effacer et recommencer')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    final s = await Navigator.push<Saison>(
        context, MaterialPageRoute(builder: (_) => const ChoixClub()));
    if (s != null && mounted) _ouvrir(s);
  }

  @override
  Widget build(BuildContext context) {
    final s = sauvegarde;
    return Scaffold(
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.sports_handball, size: 80, color: Colors.amber),
          const SizedBox(height: 10),
          Text('Sept de départ', style: Theme.of(context).textTheme.displaySmall),
          const Text('Entraîneur de handball'),
          const SizedBox(height: 40),
          if (s != null) ...[
            FilledButton.icon(
              onPressed: () => _ouvrir(s),
              icon: const Icon(Icons.play_arrow),
              label: Text('Continuer : ${s.monEquipe.nom}, saison ${s.annee}, '
                  '${s.finie ? 'saison terminée' : 'journée ${s.journee + 1}/${s.calendrier.length}'}'),
              style: FilledButton.styleFrom(padding: const EdgeInsets.all(20)),
            ),
            const SizedBox(height: 14),
          ],
          OutlinedButton.icon(
            onPressed: _nouvelle,
            icon: const Icon(Icons.add),
            label: const Text('Nouvelle partie'),
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(18)),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ choix du club

class ChoixClub extends StatefulWidget {
  const ChoixClub({super.key});
  @override
  State<ChoixClub> createState() => _ChoixClubState();
}

class _ChoixClubState extends State<ChoixClub> {
  final r = Random();
  late final List<Equipe> equipes = Saison.creerClubs(r);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Choisis ton club')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          const Text('Plus il y a d\'étoiles, plus l\'effectif est fort… et plus on '
              'attendra de toi. Un petit club, c\'est le défi !'),
          const SizedBox(height: 12),
          Expanded(
            child: GridView.count(
              crossAxisCount: 3,
              childAspectRatio: 3.2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              children: [
                for (var i = 0; i < equipes.length; i++)
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        final s = Saison.nouvelle(equipes, i, r);
                        s.enregistrer();
                        Navigator.pop(context, s);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(children: [
                          CircleAvatar(
                              radius: 16, backgroundColor: Color(equipes[i].couleur)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(equipes[i].nom,
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                    overflow: TextOverflow.ellipsis),
                                const SizedBox(height: 4),
                                etoiles(equipes[i].niveau),
                              ],
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
