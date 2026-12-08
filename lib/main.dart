import 'dart:io';
import 'package:flutter/material.dart';
import 'etat.dart';
import 'modele/dates.dart';
import 'modele/monde.dart';
import 'modele/creation.dart';
import 'ecrans/bureau.dart';
import 'ecrans/commun.dart';
import 'mise_a_jour.dart';
import 'orientation.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await chargerSensEcran();
  runApp(const Appli());
}

class Appli extends StatelessWidget {
  const Appli({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Sept de départ',
        debugShowCheckedModeBanner: false,
        theme: themeJeu(),
        builder: echelleJeu,
        home: const Accueil(),
      );
}

// ------------------------------------------------------------------ accueil

class Accueil extends StatefulWidget {
  const Accueil({super.key});
  @override
  State<Accueil> createState() => _AccueilState();
}

class _AccueilState extends State<Accueil> {
  bool charge = false;
  final parties = <int, Monde?>{};
  VersionDisponible? maj;
  double? progres;
  String? etatMaj;

  @override
  void initState() {
    super.initState();
    _lire();
    chercherMiseAJour().then((v) {
      if (mounted) setState(() => maj = v);
    });
  }

  Future<void> _mettreAJour() async {
    setState(() => progres = 0);
    final t = await installer(maj!, (p) => setState(() => progres = p));
    if (mounted) setState(() {
      etatMaj = t;
      progres = null;
    });
  }

  Future<void> _lire() async {
    for (final n in [1, 2, 3]) {
      parties[n] = await Jeu.charger(n);
    }
    if (mounted) setState(() => charge = true);
  }

  void _ouvrir([int? n]) async {
    if (n != null) {
      Jeu.emplacement = n;
      Jeu.monde = parties[n];
    }
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const Bureau()));
    parties[Jeu.emplacement] = Jeu.monde;
    if (mounted) setState(() {});
  }

  Future<void> _partager(int n) async {
    try {
      await partagerFichier(await Jeu.copiePourPartage(n));
    } catch (e) {
      if (mounted) await information(context, 'Envoi impossible', '$e');
    }
  }

  void _nouvelle(int n) async {
    Jeu.emplacement = n;
    Jeu.monde = parties[n];
    if (Jeu.monde != null) {
      final ok = await confirmer(context, 'Nouvelle partie ?', 'La partie en cours sera effacée.',
          'Effacer et recommencer');
      if (!ok || !mounted) return;
    }
    final fait = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => const ChoixClub()));
    if (fait == true && mounted) {
      parties[n] = Jeu.monde;
      _ouvrir();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.sports_handball, size: 80, color: Colors.amber),
            const SizedBox(height: 10),
            Text('Sept de départ', style: Theme.of(context).textTheme.displaySmall),
            Text('Entraîneur de handball${codeFabrication > 0 ? ' — version $codeFabrication' : ''}'),
            const BoutonRotation(),
            const SizedBox(height: 24),
            if (maj != null)
              SizedBox(
                width: 520,
                child: Card(
                  color: Colors.green.withValues(alpha: 0.2),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(children: [
                      Text('Nouvelle version disponible : ${maj!.nom}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      if (maj!.notes.isNotEmpty) Text(maj!.notes, style: const TextStyle(fontSize: 12)),
                      const SizedBox(height: 8),
                      if (progres != null) LinearProgressIndicator(value: progres),
                      if (etatMaj != null) Text(etatMaj!, style: const TextStyle(color: Colors.amber)),
                      if (progres == null)
                        FilledButton.icon(
                          onPressed: _mettreAJour,
                          icon: const Icon(Icons.system_update),
                          label: const Text('Mettre à jour'),
                        ),
                    ]),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            if (!charge) const CircularProgressIndicator(),
            if (charge)
              for (final n in [1, 2, 3])
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SizedBox(
                    width: 520,
                    child: Card(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [ListTile(
                        leading: CircleAvatar(child: Text('$n')),
                        title: Text(parties[n] == null
                            ? 'Emplacement libre'
                            : '${parties[n]!.monClub.nom} — saison ${parties[n]!.saison}-${parties[n]!.saison + 1}'),
                        subtitle: parties[n] == null
                            ? null
                            : Text('${parties[n]!.divisionDe(parties[n]!.monEquipe).nom}, ${dateAnnee(dateActuelle(parties[n]!))}'),
                        trailing: Wrap(spacing: 8, children: [
                          if (parties[n] != null)
                            FilledButton(onPressed: () => _ouvrir(n), child: const Text('Continuer')),
                          OutlinedButton(onPressed: () => _nouvelle(n), child: const Text('Nouvelle')),
                        ]),
                      ),
                        if (parties[n] != null && Platform.isAndroid)
                          TextButton.icon(
                            onPressed: () => _partager(n),
                            icon: const Icon(Icons.share, size: 18),
                            label: const Text('Envoyer cette partie au PC (LocalSend)'),
                          ),
                      ]),
                    ),
                  ),
                ),
          ]),
        ),
      )),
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
  Map<String, dynamic>? fixe;
  Monde? apercu; // un monde provisoire, pour connaître les divisions de chaque club
  int? ligue;
  String recherche = '';
  bool basSeulement = true;
  bool creation = false;

  @override
  void initState() {
    super.initState();
    Jeu.fixe().then((f) => setState(() {
          fixe = f;
          apercu = creerMondeLeger(f);
        }));
  }

  @override
  Widget build(BuildContext context) {
    final m = apercu;
    return Scaffold(
      appBar: AppBar(title: const Text('Choisis ton club'), actions: const [BoutonRotation()]),
      body: SafeArea(child: m == null || creation
          ? const Center(child: CircularProgressIndicator())
          : _liste(m)),
    );
  }

  Widget _liste(Monde m) {
    // Les équipes premières, avec leur division.
    final premieres = <int>[];
    for (var e = 0; e < m.equipes.length; e++) {
      if (m.equipes[e].numero == 1 && m.place.containsKey(e)) premieres.add(e);
    }
    final plusBasParZone = <int, int>{};
    for (final e in premieres) {
      final c = m.clubs[m.equipes[e].club];
      plusBasParZone[c.ligue] = (plusBasParZone[c.ligue] ?? 0) < m.niveauDe(e) ? m.niveauDe(e) : plusBasParZone[c.ligue]!;
    }
    final q = recherche.toLowerCase();
    final liste = premieres.where((e) {
      final c = m.clubs[m.equipes[e].club];
      if (ligue != null && c.ligue != ligue) return false;
      if (q.isNotEmpty && !c.nom.toLowerCase().contains(q)) return false;
      if (basSeulement && m.niveauDe(e) < 9) return false;
      return true;
    }).toList()
      ..sort((a, b) {
        final n = m.niveauDe(b).compareTo(m.niveauDe(a));
        return n != 0 ? n : m.clubs[m.equipes[a].club].nom.compareTo(m.clubs[m.equipes[b].club].nom);
      });
    return Padding(
      padding: const EdgeInsets.all(14),
      // L'en-tête défile avec la liste : sur un écran couché, clavier ouvert, il prenait toute la place.
      child: CustomScrollView(slivers: [
        SliverToBoxAdapter(child: Column(children: [
        const Text('Les vrais clubs amateurs de la FFHB (seniors masculins). Commencer tout en bas, '
            'c\'est n\'avoir que soi-même comme staff et quelques centaines d\'euros de budget…'),
        const SizedBox(height: 10),
        Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 260,
            child: TextField(
              decoration: const InputDecoration(labelText: 'Chercher un club', prefixIcon: Icon(Icons.search)),
              onChanged: (t) => setState(() => recherche = t),
            ),
          ),
          DropdownButton<int?>(
            value: ligue,
            hint: const Text('Toutes les ligues'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Toutes les ligues')),
              for (var i = 0; i < m.nomsLigues.length; i++)
                DropdownMenuItem(value: i, child: Text(m.nomsLigues[i])),
            ],
            onChanged: (v) => setState(() => ligue = v),
          ),
          FilterChip(
            label: const Text('Niveau départemental seulement'),
            selected: basSeulement,
            onSelected: (v) => setState(() => basSeulement = v),
          ),
          Text('${liste.length} clubs'),
        ]),
        const SizedBox(height: 8),
        ])),
        SliverList.builder(
            itemCount: liste.length,
            itemBuilder: (_, i) {
              final e = liste[i];
              final c = m.clubs[m.equipes[e].club];
              final d = m.divisionDe(e);
              return ListTile(
                dense: true,
                leading: CircleAvatar(
                    radius: 14,
                    child: Text('${d.niveau}', style: const TextStyle(fontSize: 12))),
                title: Text(c.nom),
                subtitle: Text('${d.nom} — ${m.nomZone(d)}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _choisir(c.idx),
              );
            },
        ),
      ]),
    );
  }

  void _choisir(int club) async {
    setState(() => creation = true);
    await Future.delayed(const Duration(milliseconds: 50));
    Jeu.monde = creerMonde(fixe!, club, Jeu.r.nextInt(1 << 30));
    await Jeu.sauver();
    if (mounted) Navigator.pop(context, true);
  }
}
