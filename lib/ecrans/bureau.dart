// Le bureau de l'entraîneur : tous les onglets de gestion du club.
import 'dart:math';
import 'package:flutter/material.dart';
import '../etat.dart';
import '../moteur.dart' show Match;
import '../modele/joueur.dart';
import '../modele/club.dart';
import '../modele/monde.dart';
import '../modele/vie.dart';
import '../modele/transferts.dart';
import '../modele/extras.dart';
import '../modele/carriere.dart';
import '../modele/amateurs.dart';
import '../modele/supporters.dart';
import '../modele/calendrier.dart';
import '../modele/bilan.dart' show bilanDisponible;
import '../modele/coupes.dart';
import '../modele/dates.dart';
import '../modele/departs.dart';
import '../modele/europe.dart';
import '../orientation.dart';
import '../theme.dart';
import 'calendrier.dart';
import 'combinaisons.dart';
import 'bilan_histoire.dart';
import 'commun.dart';
import 'liens.dart';
import 'stats.dart';
import 'tableau.dart';
import 'fiche_joueur.dart';
import 'ecran_match.dart';
import 'edition.dart';
import 'sept_metres.dart';

class Bureau extends StatefulWidget {
  const Bureau({super.key});
  @override
  State<Bureau> createState() => _BureauState();
}

const _onglets = [
  (Icons.home, 'Accueil'),
  (Icons.groups, 'Effectif'),
  (Icons.sports, 'Tactique'),
  (Icons.fitness_center, 'Entraîn.'),
  (Icons.badge, 'Staff'),
  (Icons.account_balance, 'Club'),
  (Icons.person_search, 'Recrutem.'),
  (Icons.leaderboard, 'Compét.'),
  (Icons.calendar_month, 'Calendrier'),
  (Icons.campaign, 'Supporters'),
];

class _BureauState extends State<Bureau> {
  int onglet = 0;
  bool occupe = false;
  final _triEffectif = TriTableau();
  bool _vueStats = false; // effectif : statistiques au lieu de la vue générale
  Monde get m => Jeu.monde!;
  Club get c => m.monClub;

  void maj() => setState(() {});

  @override
  void initState() {
    super.initState();
    Jeu.change.addListener(maj);
  }

  @override
  void dispose() {
    Jeu.change.removeListener(maj);
    super.dispose();
  }

  Future<void> sauver() => Jeu.sauver();

  @override
  Widget build(BuildContext context) {
    final etroit = ecranEtroit(context);
    final corps = Padding(
      // Une clé par onglet : chaque page s'ouvre en haut, sans garder le défilement de la précédente.
      key: ValueKey(onglet),
      padding: EdgeInsets.all(etroit || ecranBas(context) ? 4 : 10),
      child: switch (onglet) {
        0 => _accueil(),
        1 => _effectif(),
        2 => _tactique(),
        3 => _entrainement(),
        4 => _staff(),
        5 => _club(),
        6 => Recrutement(maj: maj),
        7 => _competitions(),
        8 => Calendrier(m),
        _ => _supporters(),
      },
    );
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: ecranBas(context) ? 36 : null,
        actions: const [BoutonRotation()],
        title: Row(children: [
          pastille(couleurClub(c), rayon: 8),
          const SizedBox(width: 10),
          Flexible(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Lien(() => ouvrirClub(context, m.moi), Text(c.nom, maxLines: 1, overflow: TextOverflow.ellipsis)),
              if (etroit) Text(_date, maxLines: 1, softWrap: false, style: const TextStyle(fontSize: 13, color: Colors.white70)),
            ]),
          ),
          if (!etroit) ...[
            const SizedBox(width: 14),
            Flexible(
              child: Text(m.divisionDe(m.monEquipe).nom,
                  overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, color: Colors.white70)),
            ),
            const SizedBox(width: 10),
            // La date n'est jamais coupée : ce sont les noms qui se raccourcissent.
            Text(_date, maxLines: 1, softWrap: false, style: const TextStyle(fontSize: 14, color: Colors.white)),
          ],
        ]),
      ),
      bottomNavigationBar: etroit
          ? NavigationBar(
              selectedIndex: onglet,
              onDestinationSelected: (i) => setState(() => onglet = i),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
              destinations: [for (final o in _onglets) NavigationDestination(icon: Icon(o.$1), label: o.$2)],
            )
          : null,
      body: etroit
          ? corps
          : SafeArea(
              child: Row(children: [
              // Le menu de gauche, en liste serrée.
              Container(
                width: 116,
                decoration: const BoxDecoration(color: panneauJeu, border: Border(right: BorderSide(color: bordJeu))),
                // Les lignes se resserrent pour que tout le menu tienne en hauteur.
                child: LayoutBuilder(builder: (context, bc) => ListView(padding: EdgeInsets.zero, children: [
                  for (final (i, o) in _onglets.indexed)
                    InkWell(
                      onTap: () => setState(() => onglet = i),
                      child: Container(
                        height: (bc.maxHeight / _onglets.length).clamp(25.0, ecranBas(context) ? 30.0 : 36.0),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: i == onglet ? degradeBandeau : null,
                        child: Row(children: [
                          Icon(o.$1, size: 16, color: i == onglet ? Colors.amber : Colors.white70),
                          const SizedBox(width: 6),
                          Expanded(
                              child: Text(o.$2,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(fontSize: 14, fontWeight: i == onglet ? FontWeight.bold : null))),
                        ]),
                      ),
                    ),
                ])),
              ),
              Expanded(child: corps),
            ])),
    );
  }

  String get _date => '${dateAnnee(dateActuelle(m))} · ${m.prepa > 0 ? 'préparation' : m.coupesEnAttente ? 'coupe' : m.saisonFinie ? 'fin de saison' : m.treve > 0 ? 'trêve' : 'journée ${m.semaine + 1}'}';

  // Choix du thème d'un stage intensif.
  Future<void> _stage() async {
    final cout = coutStage(m.niveauClub(m.moi));
    if (c.solde < cout) {
      await information(context, 'Pas assez d\'argent', 'Un stage coûte ${euros(cout)} et le club a ${euros(c.solde)}.');
      return;
    }
    final theme = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        titlePadding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
        title: Text('Stage intensif (${euros(cout)})', style: Theme.of(ctx).textTheme.titleLarge),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Text('Deux semaines : 3 jours de vacances, une semaine de stage, puis du repos.', style: TextStyle(color: Colors.white70)),
          ),
          for (final t in themesStage.entries)
            SimpleDialogOption(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              onPressed: () => Navigator.pop(ctx, t.key),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.key, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
                Text(t.value.$1, style: const TextStyle(fontSize: 13)),
              ]),
            ),
        ],
      ),
    );
    if (theme == null || !mounted) return;
    final bilan = stageIntensif(m, theme, Jeu.r);
    setState(() {});
    sauver();
    await information(context, 'Bilan du stage', bilan);
  }

  Future<void> _passerTreve(bool repos) async {
    passerTreve(m, Jeu.r, repos: repos);
    setState(() {});
    await sauver();
  }

  // ================================================================ accueil

  Widget _accueil() {
    if (m.limoge) {
      return ListView(children: [
        carte([
          titre(context, 'Vous avez été remercié'),
          Text(m.offresEmploi.isEmpty
              ? 'Aucun club ne vous propose de poste pour l\'instant. Vous pouvez lancer une nouvelle partie depuis l\'écran d\'accueil.'
              : 'Ces clubs vous proposent de rebondir :'),
          for (final cl in m.offresEmploi)
            ListTile(
              title: Text(m.clubs[cl].nom),
              subtitle: Text('Niveau ${m.niveauClub(cl)}'),
              trailing: FilledButton(
                onPressed: () => setState(() {
                  changerDeClub(m, cl);
                  sauver();
                }),
                child: const Text('Accepter'),
              ),
            ),
        ]),
      ]);
    }
    final rc = m.monMatchDeLaSemaine();
    final prochaine = m.semaine + 1;
    final p = m.pouleDe(m.monEquipe);
    Rencontre? aVenir;
    if (prochaine <= p.journees.length) {
      aVenir = p.journees[prochaine - 1].where((x) => x.concerne(m.monEquipe)).firstOrNull;
    }
    final treve = treveEnCours(m);
    final coupe = m.coupesEnAttente ? monMatchDeCoupe(m, Jeu.r) : null;
    final stage = (m.prepa > 0 || aVenir == null) && peutFaireStage(m);
    Widget boutonStage() => OutlinedButton.icon(
        onPressed: occupe ? null : _stage, icon: const Icon(Icons.cabin, size: 18), label: const Text('Stage intensif'));
    final nonLus = m.messages.where((x) => !x.lu).length;
    final gauche = <Widget>[
      carte([
        titre(context, m.prepa > 0
            ? 'Préparation de reprise : encore ${pluriel(m.prepa, 'semaine')}'
            : coupe != null
                ? 'Match de coupe'
            : m.saisonFinie
                ? 'Saison terminée'
                : treve != null
                ? '${treve.nom} : ${pluriel(m.treve, 'semaine')} sans match'
                : (aVenir == null ? 'Semaine sans match' : 'Prochain match')),
        if (coupe != null) _affiche(coupe.r, 0, coupe: coupe) else if (aVenir != null) _affiche(aVenir, prochaine),
        if (m.saisonFinie && coupe == null) const Text('Tous les matchs sont joués. Place au bilan !'),
        const SizedBox(height: 12),
        if (occupe) const LinearProgressIndicator(),
        Wrap(spacing: 10, runSpacing: 8, children: [
          if (m.prepa > 0) ...[
            FilledButton.icon(
              onPressed: occupe
                  ? null
                  : () async {
                      semainePreparation(m, Jeu.r);
                      setState(() {});
                      await sauver();
                    },
              icon: const Icon(Icons.fitness_center),
              label: const Text('Semaine de préparation suivante'),
            ),
            OutlinedButton(
              onPressed: occupe
                  ? null
                  : () async {
                      while (m.prepa > 0) {
                        semainePreparation(m, Jeu.r);
                      }
                      setState(() {});
                      await sauver();
                    },
              child: const Text('Passer la préparation'),
            ),
            if (stage) boutonStage(),
          ] else if (coupe != null) ...[
            FilledButton.icon(
              onPressed: occupe ? null : () => _jouerCoupe(coupe, true),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Jouer le match'),
            ),
            OutlinedButton.icon(
              onPressed: occupe ? null : () => _jouerCoupe(coupe, false),
              icon: const Icon(Icons.fast_forward),
              label: const Text('Résultat direct'),
            ),
          ] else if (m.saisonFinie)
            FilledButton.icon(
              onPressed: occupe ? null : _finDeSaison,
              icon: const Icon(Icons.emoji_events),
              label: const Text('Terminer la saison'),
            )
          else if (treve != null) ...[
            FilledButton.icon(
                onPressed: occupe ? null : _stage, icon: const Icon(Icons.cabin, size: 18), label: const Text('Stage intensif')),
            OutlinedButton(onPressed: occupe ? null : () => _passerTreve(false), child: const Text('Entraînement léger')),
            OutlinedButton(onPressed: occupe ? null : () => _passerTreve(true), child: const Text('Repos complet')),
          ] else if (aVenir != null) ...[
            FilledButton.icon(
              onPressed: occupe ? null : () => _jouer(true),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Jouer le match'),
            ),
            OutlinedButton.icon(
              onPressed: occupe ? null : () => _jouer(false),
              icon: const Icon(Icons.fast_forward),
              label: const Text('Résultat direct'),
            ),
          ] else ...[
            FilledButton.icon(
              onPressed: occupe ? null : () => _jouer(false),
              icon: const Icon(Icons.skip_next),
              label: Text(m.semaine == 0 ? 'Commencer la saison' : 'Semaine suivante'),
            ),
            if (stage) boutonStage(),
          ],
        ]),
        if (aVenir != null || coupe != null) ...[
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: () => information(context, 'Rapport sur l\'adversaire',
                rapportAdversaire(m, (coupe?.r ?? aVenir!).dom == m.monEquipe ? (coupe?.r ?? aVenir!).ext : (coupe?.r ?? aVenir!).dom)),
            icon: const Icon(Icons.assignment, size: 18),
            label: Text(c.staffDe(Role.adjoint) != null ? 'Rapport de l\'adjoint' : 'Observer l\'adversaire'),
          ),
        ],
        if (bilanDisponible(m) && m.prepa == 0)
          TextButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EcranBilan())),
            icon: const Icon(Icons.insights, size: 18),
            label: const Text('Bilan : progrès et conseils'),
          ),
        if (!m.saisonFinie && m.semaine > 0)
          TextButton.icon(
            onPressed: occupe ? null : _vacances,
            icon: const Icon(Icons.beach_access, size: 18),
            label: const Text('Simuler jusqu\'à la fin de la saison'),
          ),
      ]),
      _departs(),
      carte([
        titre(context, 'Le président'),
        Text('Objectif : ${m.objectif}'),
        const SizedBox(height: 6),
        Row(children: [
          const Text('Confiance : '),
          Expanded(
            child: LinearProgressIndicator(
              value: m.confiance / 100,
              minHeight: 8,
              color: m.confiance >= 50 ? Colors.greenAccent : m.confiance >= 25 ? Colors.amber : Colors.redAccent,
            ),
          ),
          const SizedBox(width: 8),
          Text('${m.confiance} %'),
        ]),
        const SizedBox(height: 6),
        Text('Trésorerie : ${euros(c.solde)}'),
        Text('Ta réputation d\'entraîneur : ${m.reputationCoach}/100'),
        TextButton(
          onPressed: m.rallongeDemandee
              ? null
              : () async {
                  final t = demanderRallonge(m, Jeu.r);
                  setState(() {});
                  sauver();
                  await information(context, 'Le président', t);
                },
          child: const Text('Demander une rallonge budgétaire'),
        ),
      ]),
      if (m.prepa > 0) _preparation(),
      if (m.jeunesProposes.isNotEmpty) _jeunes(),
      if (m.conflits.isNotEmpty) _conflits(),
      if (m.offres.isNotEmpty) _offres(),
      if (m.offresEmploi.isNotEmpty) _offresEmploi(),
      _miniClassement(),
      if (m.actualites.isNotEmpty)
        carte([
          titre(context, 'Actualités'),
          for (final a in m.actualites.take(8)) TexteLie(a, style: const TextStyle(fontSize: 12)),
        ]),
    ];
    final droite = carte([
      titre(context, 'Messages${nonLus > 0 ? ' ($nonLus non lus)' : ''}'),
      for (final msg in m.messages.take(60))
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          dense: true,
          title: Text(msg.titre,
              style: TextStyle(fontWeight: msg.lu ? FontWeight.normal : FontWeight.bold)),
          subtitle: Text(msg.date ?? 'Saison ${msg.saison}, ${msg.semaine == 0 ? 'avant-saison' : 'journée ${msg.semaine}'}',
              style: const TextStyle(fontSize: 11)),
          onExpansionChanged: (_) => setState(() => msg.lu = true),
          children: [Align(alignment: Alignment.centerLeft, child: TexteLie(msg.texte)), const SizedBox(height: 8)],
        ),
    ]);
    return LayoutBuilder(builder: (_, bc) {
      if (bc.maxWidth < 900) {
        // Une seule liste : deux défilements imbriqués empêchaient d'atteindre le bas.
        return ListView(children: [...gauche, droite]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: ListView(children: gauche)),
        const SizedBox(width: 12),
        Expanded(child: SingleChildScrollView(child: droite)),
      ]);
    });
  }

  // Ceux qui pensent partir, et les contrats qui se terminent.
  Widget _departs() {
    final l = [
      for (final d in m.departs)
        if (!d.accepte && joueurDuDepart(m, d) != null) (d, joueurDuDepart(m, d)!),
    ];
    final fins = m.saisonFinie || m.semaine * 2 < m.nbJournees
        ? <Joueur>[]
        : [for (final j in m.effectifDe(m.moi)) if (j.salaire > 0 && j.finContrat <= m.saison && m.niveauClub(m.moi) < 6) j];
    if (l.isEmpty && fins.isEmpty) return const SizedBox.shrink();
    Future<void> faire(String t) async {
      setState(() {});
      sauver();
      await information(context, 'Réponse', t);
    }

    final places = m.niveauClub(m.moi) <= 2 ? <String, int>{} : placesEmploi(m);
    return carte([
      titre(context, 'Ils pensent à partir'),
      for (final (d, j) in l) ...[
        TexteLie('${j.complet} (${nomPoste[j.poste]!.toLowerCase()}) ${texteRaison(d.raison)}. '
            '${d.echeance > 0 ? 'Départ le ${dateLongue(dateSemaine(m, d.echeance))}.' : 'Départ en fin de saison.'}', joueurs: [j]),
        if (d.promesse != null)
          Text('Temps de jeu promis : ${promesseTenue(m, d, j) ? 'promesse tenue pour l\'instant' : 'il ne joue pas assez, il va partir'}.',
              style: TextStyle(fontSize: 13, color: promesseTenue(m, d, j) ? Colors.greenAccent : Colors.orangeAccent)),
        Wrap(spacing: 6, runSpacing: 4, children: [
          if (!d.parle) OutlinedButton(onPressed: () => faire(retenirParDiscussion(m, d, Jeu.r)), child: const Text('Le convaincre')),
          for (final e in places.keys)
            OutlinedButton(onPressed: () => faire(retenirParTravail(m, d, e)), child: Text('Travail : ${nomEmployeur(e)}')),
          if (peutPromettre(d)) OutlinedButton(onPressed: () => faire(promettreTempsDeJeu(m, d)), child: const Text('Promettre du temps de jeu')),
          if (d.promesse == null)
            TextButton(
                onPressed: () {
                  setState(() => d.accepte = true);
                  sauver();
                },
                child: const Text('Le laisser partir')),
        ]),
        const SizedBox(height: 8),
      ],
      if (fins.isNotEmpty) ...[
        const Text('Contrats qui se terminent (touche un joueur pour prolonger) :', style: TextStyle(fontWeight: FontWeight.bold)),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final j in fins) OutlinedButton(onPressed: () => _fiche(j), child: Text(j.complet)),
        ]),
      ],
    ]);
  }

  Future<void> _jouerCoupe(MatchCoupe x, bool anime) async {
    setState(() => occupe = true);
    final avant = m.messages.firstOrNull;
    if (anime) {
      final match = preparerMatch(m, x.r.dom, x.r.ext, Jeu.r, neutre: x.neutre);
      final joue = await Navigator.push<Match>(
          context, MaterialPageRoute(builder: (_) => EcranMatch(match, x.r.dom == m.monEquipe ? 0 : 1, c.tactique)));
      if (joue == null) {
        if (mounted) setState(() => occupe = false);
        return;
      }
      avancerCoupes(m, Jeu.r, dirige: joue, arret: true);
    } else {
      simulerMaCoupe(m, Jeu.r);
    }
    final nouveaux = m.messages.takeWhile((y) => !identical(y, avant)).toList().reversed;
    sauver();
    if (!mounted) return;
    setState(() => occupe = false);
    await information(context, x.nom, nouveaux.map((y) => '${y.titre}\n${y.texte}').join('\n\n'));
  }

  Widget _affiche(Rencontre r, int journee, {MatchCoupe? coupe}) {
    Widget eq(int e) {
      final cl = m.clubs[m.equipes[e].club];
      final rang = coupe != null ? 0 : m.classement(m.pouleDe(e)).indexWhere((l) => l.equipe == e) + 1;
      return Lien.equipe(context, m, e, Column(children: [
        pastille(couleurClub(cl), rayon: 12),
        const SizedBox(height: 6),
        Text(m.nomEquipe(e),
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.bold, color: e == m.monEquipe ? Colors.amber : null)),
        if (coupe != null)
          Text(m.divisionDe(e).nom, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12))
        else if (m.semaine > 0) Text('${rang == 1 ? '1er' : '${rang}e'} du classement', style: const TextStyle(fontSize: 12)),
      ]));
    }

    return Column(children: [
      etiquetteCompetition(coupe?.competition ?? Competition.championnat),
      const SizedBox(height: 4),
      Text('${coupe?.nom ?? 'Journée $journee'} — ${dateLongue(coupe == null ? dateSemaine(m, journee) : dateCoupe(m, m.semaine, coupe.competition))} — ${coupe?.neutre ?? false ? 'terrain neutre' : r.dom == m.monEquipe ? 'à domicile' : 'à l\'extérieur'}${estDerby(m, r.dom, r.ext) ? ' — DERBY !' : ''}',
          style: const TextStyle(color: Colors.white70)),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: eq(r.dom)),
        const Text('contre'),
        Expanded(child: eq(r.ext)),
      ]),
    ]);
  }

  Widget _preparation() {
    final adv = adversairesAmicaux(m);
    return carte([
      titre(context, 'Préparation de la saison'),
      Text('Les joueurs reviennent de vacances : quelques semaines pour retrouver la forme, intégrer les recrues '
          '(la période de mutations est ouverte) et jouer des matchs amicaux, un par semaine. '
          'Matchs amicaux joués : ${m.amicaux}. Cohésion du groupe : ${c.cohesion} %.',
          style: const TextStyle(fontSize: 12)),
      if (!m.amicalCetteSemaine)
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final e in adv)
            OutlinedButton(
              onPressed: () async {
                final t = jouerAmical(m, e, Jeu.r);
                setState(() {});
                sauver();
                await information(context, 'Match amical', t);
              },
              child: Text('Contre ${m.nomEquipe(e)}'),
            ),
        ]),
    ]);
  }

  Widget _jeunes() => carte([
        titre(context, 'Les -18 ans qui montent en seniors'),
        const Text('Les jeunes du club arrivent de la catégorie d\'âge inférieure. Intègre ceux qui ont de l\'avenir : '
            'ils coûtent peu et progressent vite. Les autres ne seront pas gardés.',
            style: TextStyle(fontSize: 12, color: Colors.white60)),
        for (final j in [...m.jeunesProposes])
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Lien(() => ouvrirJoueur(context, j, consultation: true), Text('${j.complet} — ${nomPoste[j.poste]}, ${j.age} ans, ${j.taille} cm')),
            subtitle: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              const Text('Niveau'),
              etoilesJoueur(j.note),
              const Text('Potentiel'),
              etoiles(etoilesNiveau(j.potentiel - 2), max: etoilesNiveau(j.potentiel + 2)),
              Text(j.infoP.nom),
            ]),
            trailing: Wrap(spacing: 6, children: [
              TextButton(
                  onPressed: () => setState(() {
                        m.jeunesProposes.remove(j);
                        sauver();
                      }),
                  child: const Text('Non')),
              FilledButton(
                onPressed: () => setState(() {
                  m.jeunesProposes.remove(j);
                  final pris = m.effectifDe(m.moi).map((x) => x.numero).toSet();
                  var n = 20;
                  while (pris.contains(n)) {
                    n++;
                  }
                  j.numero = n;
                  m.effectifDe(m.moi).add(j);
                  m.message('Intégration', '${j.complet} rejoint le groupe seniors.');
                  sauver();
                }),
                child: const Text('Intégrer'),
              ),
            ]),
          ),
      ]);

  Widget _conflits() => carte([
        titre(context, 'Vie du vestiaire'),
        for (final k in [...m.conflits]) ...[
          TexteLie(k.texte),
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (var i = 0; i < reponsesConflit(k).length; i++)
              OutlinedButton(
                onPressed: () async {
                  final t = resoudreConflit(m, k, i, Jeu.r);
                  setState(() {});
                  sauver();
                  await information(context, 'Vie du vestiaire', t);
                },
                child: Text(reponsesConflit(k)[i]),
              ),
          ]),
          const SizedBox(height: 8),
        ],
      ]);

  Widget _supporters() {
    final s = m.supporters;
    Widget barre(String t, int v, Color col) => Row(children: [
          SizedBox(width: 130, child: Text(t)),
          Expanded(child: LinearProgressIndicator(value: v / 100, minHeight: 9, color: col)),
          const SizedBox(width: 8),
          SizedBox(width: 44, child: Text('$v %')),
        ]);
    return ListView(children: [
      carte([
        titre(context, nomSupporters(c)),
        barre('Satisfaction', s.satisfaction, s.satisfaction >= 60 ? Colors.greenAccent : s.satisfaction >= 35 ? Colors.amber : Colors.redAccent),
        const SizedBox(height: 6),
        barre('Ambiance en salle', s.ambiance, Colors.orangeAccent),
        const SizedBox(height: 8),
        Text('Une salle chaude pousse l\'équipe : avantage du terrain ${(s.bonusDomicile * 100).toStringAsFixed(1)} points de réussite au tir.',
            style: const TextStyle(fontSize: 12, color: Colors.white60)),
      ]),
      carte([
        titre(context, 'Chiffres de la saison'),
        Text('Abonnés : ${s.abonnes}'),
        Text('Affluence moyenne : ${s.moyenne} (${s.affluences.length} matchs à domicile)'),
        Text('Record d\'affluence : ${s.record}'),
        Text('Capacité de la salle : ${capaciteSalle[c.palier(Inst.salle)]} places'),
        if (s.affluences.isNotEmpty) Text('Dernières affluences : ${s.affluences.reversed.take(8).join(' · ')}'),
      ]),
      carte([
        titre(context, 'Ce qu\'ils attendent cette saison'),
        Text(s.attente),
        Text('Avancement : ${s.progresAttente}', style: const TextStyle(fontSize: 12, color: Colors.white60)),
        const SizedBox(height: 6),
        const Text('Ce qui les fait réagir : les résultats (surtout les derbys), les larges victoires, les jeunes du club '
            'qui jouent, les beaux gestes, le prix des places, le départ des meilleurs joueurs.',
            style: TextStyle(fontSize: 12, color: Colors.white60)),
      ]),
    ]);
  }

  Widget _offresEmploi() => carte([
        titre(context, 'Des clubs veulent vous engager'),
        for (final cl in [...m.offresEmploi])
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Lien(() => ouvrirClub(context, cl), Text(m.clubs[cl].nom)),
            subtitle: Text('Niveau ${m.niveauClub(cl)}'),
            trailing: Wrap(spacing: 6, children: [
              TextButton(
                  onPressed: () => setState(() {
                        m.offresEmploi.remove(cl);
                        sauver();
                      }),
                  child: const Text('Refuser')),
              FilledButton(
                onPressed: () async {
                  if (await confirmer(context, 'Changer de club ?', 'Vous quitterez ${c.nom} pour ${m.clubs[cl].nom}.', 'Oui')) {
                    setState(() => changerDeClub(m, cl));
                    sauver();
                  }
                },
                child: const Text('Accepter'),
              ),
            ]),
          ),
      ]);

  Future<void> _vacances() async {
    if (!await confirmer(context, 'Simuler la fin de saison ?',
        'Tous les matchs restants seront joués automatiquement, avec tes consignes actuelles.', 'Simuler')) {
      return;
    }
    setState(() => occupe = true);
    await Future.delayed(const Duration(milliseconds: 30));
    while (!m.saisonFinie) {
      semaineSuivante(m, Jeu.r);
    }
    await sauver();
    if (mounted) setState(() => occupe = false);
  }

  Widget _offres() {
    final eff = m.effectifDe(m.moi);
    return carte([
      titre(context, 'Offres reçues'),
      for (final o in [...m.offres])
        if (eff.any((j) => j.id == o.joueur))
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: TexteLie('${m.clubs[o.club].nom} veut ${eff.firstWhere((j) => j.id == o.joueur).complet}', joueurs: eff),
            subtitle: Text('Niveau ${m.niveauClub(o.club)} · propose ${euros(o.indemnite)}'),
            trailing: Wrap(spacing: 6, children: [
              TextButton(
                onPressed: () => setState(() {
                  refuserOffre(m, o);
                  sauver();
                }),
                child: const Text('Refuser'),
              ),
              FilledButton(
                onPressed: () async {
                  if (await confirmer(context, 'Accepter ?', 'Le joueur quittera le club.', 'Accepter')) {
                    setState(() => accepterOffre(m, o, Jeu.r));
                    sauver();
                  }
                },
                child: const Text('Accepter'),
              ),
            ]),
          ),
    ]);
  }

  Widget _miniClassement() {
    final p = m.pouleDe(m.monEquipe);
    final cl = m.classement(p);
    return carte([
      titre(context, '${m.divisionDe(m.monEquipe).nom} — ${p.nom}'),
      for (var i = 0; i < cl.length; i++)
        Container(
          color: cl[i].equipe == m.monEquipe ? Colors.amber.withValues(alpha: 0.15) : null,
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            SizedBox(width: 26, child: Text('${i + 1}')),
            Expanded(child: Lien.equipe(context, m, cl[i].equipe, Text(m.nomEquipe(cl[i].equipe), overflow: TextOverflow.ellipsis))),
            SizedBox(width: 30, child: Text('${cl[i].j}', textAlign: TextAlign.right)),
            SizedBox(width: 44, child: Text('${cl[i].diff > 0 ? '+' : ''}${cl[i].diff}', textAlign: TextAlign.right)),
            SizedBox(width: 36, child: Text('${cl[i].pts}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.bold))),
          ]),
        ),
    ]);
  }

  Future<void> _jouer(bool anime) async {
    setState(() => occupe = true);
    final rc = () {
      final p = m.pouleDe(m.monEquipe);
      final j = m.semaine + 1;
      if (j > p.journees.length) return null;
      return p.journees[j - 1].where((x) => x.concerne(m.monEquipe)).firstOrNull;
    }();
    Match? joue;
    if (rc != null && anime) {
      final match = preparerMatch(m, rc.dom, rc.ext, Jeu.r);
      final moi = rc.dom == m.monEquipe ? 0 : 1;
      joue = await Navigator.push<Match>(
          context, MaterialPageRoute(builder: (_) => EcranMatch(match, moi, c.tactique)));
      if (joue == null) {
        setState(() => occupe = false);
        return;
      }
    }
    await Future.delayed(const Duration(milliseconds: 30));
    semaineSuivante(m, Jeu.r, monMatch: joue, dirigerCoupes: true);
    await sauver();
    if (!mounted) return;
    setState(() => occupe = false);
    if (rc != null) {
      final p = m.pouleDe(m.monEquipe);
      final res = p.journees[m.semaine - 1];
      final q = conference(m, rc, Jeu.r);
      if (q != null && mounted) {
        final choix = await showDialog<(String, int, int)>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => SimpleDialog(
            title: const Text('Conférence de presse'),
            children: [
              Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Text(q.texte)),
              const SizedBox(height: 8),
              for (final x in q.reponses)
                SimpleDialogOption(onPressed: () => Navigator.pop(ctx, x), child: Text(x.$1)),
            ],
          ),
        );
        if (choix != null) {
          repondre(m, choix);
          await sauver();
        }
      }
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Journée ${m.semaine}, ${dateLongue(dateSemaine(m, m.semaine))} — ${p.nom}'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [for (final x in res) _ligneResultat(x)])),
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
    }
  }

  Widget _ligneResultat(Rencontre x) {
    final moi = x.concerne(m.monEquipe);
    final st = TextStyle(fontWeight: moi ? FontWeight.bold : null, color: moi ? Colors.amber : null);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Expanded(child: Lien.equipe(context, m, x.dom, Text(m.nomEquipe(x.dom), textAlign: TextAlign.right, style: st))),
        SizedBox(
            width: 70,
            child: Text(x.jouee ? '${x.bd} - ${x.be}' : '-', textAlign: TextAlign.center, style: st)),
        Expanded(child: Lien.equipe(context, m, x.ext, Text(m.nomEquipe(x.ext), style: st))),
      ]),
    );
  }

  Future<void> _finDeSaison() async {
    setState(() => occupe = true);
    await Future.delayed(const Duration(milliseconds: 30));
    final b = finDeSaison(m, Jeu.r);
    viderApercus();
    await sauver();
    if (!mounted) return;
    setState(() => occupe = false);
    await information(context, 'Bilan de la saison', b.lignes.join('\n'));
  }

  // ================================================================ effectif

  // Les cinq premiers de la poule pour une statistique.
  Widget _palmaresJoueurs(Poule p, String nom, String unite, num Function(Joueur) f) {
    final l = [
      for (final e in p.equipes)
        if (m.equipes[e].numero == 1)
          for (final j in m.clubs[m.equipes[e].club].effectif ?? <Joueur>[])
            if (f(j) > 0) (j, m.clubs[m.equipes[e].club]),
    ]..sort((a, b) => f(b.$1).compareTo(f(a.$1)));
    String nb(num v) => v is int ? '$v' : v.toStringAsFixed(1);
    return carte([
      titre(context, nom),
      for (final (j, cl) in l.take(5)) TexteLie('${j.complet} (${cl.nom}) : ${nb(f(j))} $unite', joueurs: [j]),
    ]);
  }

  Widget _effectif() {
    final eff = [...m.effectifDe(m.moi)]
      ..sort((a, b) => a.poste.index != b.poste.index ? a.poste.index.compareTo(b.poste.index) : b.note.compareTo(a.note));
    final camp = campDe(m, m.moi);
    final tit = camp.terrain.values.toSet();
    final surFeuille = camp.feuille.toSet();
    return LayoutBuilder(builder: (context, bc) {
      final (entete, lignes) = tableau<Joueur>(
        largeur: bc.maxWidth,
        colonnes: colonnesEffectif(titulaires: tit, feuille: surFeuille, capitaine: c.capitaine, large: bc.maxWidth > 560),
        lignes: eff,
        tri: _triEffectif,
        maj: maj,
        toucher: _fiche,
      );
      return Column(children: [
        Row(children: [
          OutlinedButton.icon(
            onPressed: () => setState(() => _vueStats = !_vueStats),
            icon: Icon(_vueStats ? Icons.groups : Icons.bar_chart, size: 18),
            label: Text(_vueStats ? 'Général' : 'Stats'),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text('${pluriel(eff.length, 'joueur')} · ${euros(masseSalariale(c))} / mois',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70)),
          ),
          OutlinedButton(
            onPressed: () => setState(() {
              c.titulaires.clear();
              sauver();
            }),
            child: Text(bc.maxWidth > 560 ? 'Composition automatique' : 'Compo auto'),
          ),
          const SizedBox(width: 6),
          OutlinedButton(onPressed: _ajouterCopain, child: Text(bc.maxWidth > 560 ? 'Ajouter un joueur' : 'Ajouter')),
        ]),
        if (_vueStats)
          Expanded(child: TableauStats([for (final j in eff) LigneStats.saison(j)], saison: true, toucher: _fiche))
        else ...[entete, Expanded(child: ListView(children: lignes))],
      ]);
    });
  }

  Future<void> _ajouterCopain() async {
    final niv = m.niveauClub(m.moi);
    final j = creerJoueur(Jeu.r, Poste.dc, noteDuNiveau(niv), m.saison, age: 25, niveauDivision: niv);
    j.salaire = 0;
    final pris = m.effectifDe(m.moi).map((x) => x.numero).toSet();
    while (pris.contains(j.numero)) {
      j.numero = j.numero % 99 + 1;
    }
    final ok = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => EditionJoueur(j, nouveau: true)));
    if (ok == true) {
      setState(() => m.effectifDe(m.moi).add(j));
      m.message('Nouveau joueur', '${j.complet} rejoint le club (mode édition).');
      await sauver();
    }
  }

  Future<void> _fiche(Joueur j) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => FicheJoueur(j)));
    await sauver();
    if (mounted) setState(() {});
  }

  // ================================================================ tactique

  Widget _tactique() {
    final eff = m.effectifDe(m.moi);
    final t = c.tactique;
    final camp = campDe(m, m.moi);
    Widget choix<T>(String label, T valeur, Map<T, String> noms, ValueChanged<T> f, [String? aide]) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
            DropdownButton<T>(
              value: valeur,
              isExpanded: true,
              items: [for (final e in noms.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: (v) => setState(() {
                f(v as T);
                sauver();
              }),
            ),
            if (aide != null) Text(aide, style: const TextStyle(fontSize: 12, color: Colors.white60)),
          ]),
        );
    return ListView(children: [
      carte([
        titre(context, 'Consignes de jeu'),
        choix('Défense', t.defense, nomSysteme, (v) => t.defense = v,
            '${aideSysteme[t.defense]}\nMaîtrise par ton équipe : ${c.autoDef[t.defense] ?? 30} %'),
        choix('Attaque', t.style, nomStyle, (v) => t.style = v, 'Maîtrise par ton équipe : ${c.autoAtt[t.style] ?? 30} %'),
        Text(
            'Un système mal maîtrisé perd beaucoup de son efficacité, surtout en amateur : travaille-le à '
            'l\'entraînement (thème « Tactique et mental ») et en match. Les systèmes délaissés s\'oublient peu à peu.',
            style: const TextStyle(fontSize: 12, color: Colors.white60)),
        const SizedBox(height: 8),
        choix('Rythme', t.rythme, nomRythme, (v) => t.rythme = v),
        choix('Jouer à 7 contre 6 (sans gardien)', t.septSix, nomSeptSix, (v) => t.septSix = v,
            'Un joueur de champ remplace le gardien en attaque : plus de solutions, mais le but est vide si on perd le ballon.'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Défense individuelle sur le meilleur tireur adverse'),
          subtitle: const Text('Le muselle, mais laisse un peu plus d\'espace aux autres.', style: TextStyle(fontSize: 12)),
          value: t.individuelle,
          onChanged: (v) => setState(() {
            t.individuelle = v;
            sauver();
          }),
        ),
      ]),
      carte([
        titre(context, 'Combinaisons d\'attaque'),
        ReglageCombinaisons(t, () {
          setState(() {});
          sauver();
        }),
      ]),
      carte([
        titre(context, 'Exclusions de 2 minutes'),
        ReglageExclusions(t, () {
          setState(() {});
          sauver();
        }),
      ]),
      carte([
        titre(context, 'Le sept de départ'),
        const Text('Laisse « Automatique » pour que le staff aligne les joueurs les plus en forme.',
            style: TextStyle(fontSize: 12, color: Colors.white60)),
        for (final p in ordrePostes)
          ligneReglage(context, nomPoste[p]!, [
            Expanded(
              child: DropdownButton<int?>(
                isExpanded: true,
                value: c.titulaires.where((id) => eff.any((j) => j.id == id && j.poste == p)).firstOrNull,
                items: [
                  DropdownMenuItem(value: null, child: Text('Automatique (${camp.terrain[p]?.complet ?? '—'})')),
                  for (final j in eff.where((j) => j.poste == p && j.disponible))
                    DropdownMenuItem(value: j.id, child: Text('${j.complet} (${texteEtoiles(etoilesNiveau(j.note))}, forme ${j.forme} %)')),
                ],
                onChanged: (id) => setState(() {
                  c.titulaires.removeWhere((x) => eff.any((j) => j.id == x && j.poste == p));
                  if (id != null) c.titulaires.add(id);
                  sauver();
                }),
              ),
            ),
          ]),
      ]),
      carte([
        titre(context, 'Temps de jeu partagé'),
        const Text('Pour chaque poste, choisis un joueur en relais et la part du temps de jeu du titulaire : '
            'il joue le début de chaque mi-temps, son relais la fin. « Automatique » : le staff remplace '
            'selon la fatigue. Tu peux toujours changer à la main pendant un temps mort ou à la mi-temps.',
            style: TextStyle(fontSize: 12, color: Colors.white60)),
        for (final p in ordrePostes)
          ligneReglage(context, nomPoste[p]!, [
            Expanded(
              child: DropdownButton<int?>(
                isExpanded: true,
                value: c.partage[p] != null && eff.any((j) => j.id == c.partage[p]!.$1) ? c.partage[p]!.$1 : null,
                items: [
                  const DropdownMenuItem(value: null, child: Text('Automatique (selon la fatigue)')),
                  for (final j in eff.where((j) => j.disponible && j != camp.terrain[p]))
                    DropdownMenuItem(value: j.id, child: Text('Relais : ${j.complet} (${abrPoste[j.poste]})')),
                ],
                onChanged: (id) => setState(() {
                  if (id == null) {
                    c.partage.remove(p);
                  } else {
                    c.partage[p] = (id, c.partage[p]?.$2 ?? 70);
                  }
                  sauver();
                }),
              ),
            ),
            if (c.partage[p] != null) ...[
              const SizedBox(width: 8),
              DropdownButton<int>(
                value: c.partage[p]!.$2,
                items: [for (final x in [90, 80, 75, 70, 60, 50]) DropdownMenuItem(value: x, child: Text('$x % / ${100 - x} %'))],
                onChanged: (x) => setState(() {
                  c.partage[p] = (c.partage[p]!.$1, x!);
                  sauver();
                }),
              ),
            ],
          ]),
      ]),
      carte([
        titre(context, 'Rotations attaque / défense'),
        const Text('Un joueur attaque, un autre défend à sa place : ils s\'échangent à chaque changement de possession. '
            'Sur une contre-attaque, pas le temps de changer : ceux qui sont sur le terrain y restent.',
            style: TextStyle(fontSize: 12, color: Colors.white60)),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Laisser faire le staff'),
          subtitle: Text(
              camp.enDefense.isEmpty
                  ? 'Aucune rotation en ce moment.'
                  : 'En ce moment : ${camp.enDefense.entries.map((e) => '${e.value.court} défend pour ${camp.terrain[e.key]?.court ?? '—'}').join(', ')}.',
              style: const TextStyle(fontSize: 12)),
          value: c.rotationsAuto,
          onChanged: (v) => setState(() {
            c.rotationsAuto = v;
            // On part de ce que faisait le staff.
            if (!v && c.rotations.isEmpty) c.rotations.addAll(camp.enDefense.map((p, j) => MapEntry(p, j.id)));
            sauver();
          }),
        ),
        if (!c.rotationsAuto)
          for (final p in ordrePostes.skip(1))
            ligneReglage(context, '${abrPoste[p]} : ${camp.terrain[p]?.court ?? '—'}', [
              Expanded(
                child: DropdownButton<int?>(
                  key: ValueKey('rotation-${p.name}'),
                  isExpanded: true,
                  value: eff.any((j) => j.id == c.rotations[p] && j.poste != Poste.gb) ? c.rotations[p] : null,
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Il défend lui-même')),
                    for (final j in eff.where((j) => j.id == c.rotations[p] || (j.poste != Poste.gb && j.disponible && !camp.terrain.values.contains(j))).toList()
                      ..sort((a, b) => b.noteA(Poste.def).compareTo(a.noteA(Poste.def))))
                      DropdownMenuItem(
                          value: j.id,
                          child: Text('Défend : ${j.court} (${abrPoste[j.poste]}, ${texteEtoiles(etoilesNiveau(j.noteA(Poste.def)))})',
                              overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (id) => setState(() {
                    c.rotations.removeWhere((q, x) => x == id || q == p);
                    if (id != null) c.rotations[p] = id;
                    sauver();
                  }),
                ),
              ),
            ]),
      ]),
      carte([
        titre(context, 'Rôles'),
        ligneReglage(context, 'Capitaine', [
          Expanded(
            child: DropdownButton<int?>(
              isExpanded: true,
              value: eff.any((j) => j.id == c.capitaine) ? c.capitaine : null,
              items: [
                const DropdownMenuItem(value: null, child: Text('—')),
                for (final j in eff) DropdownMenuItem(value: j.id, child: Text('${j.complet} (leadership ${j.v(Attr.leadership)})')),
              ],
              onChanged: (v) => setState(() {
                c.capitaine = v;
                sauver();
              }),
            ),
          ),
        ]),
      ]),
      carte([
        titre(context, 'Jets de 7 m'),
        Reglage7m(c, eff, () {
          setState(() {});
          sauver();
        }),
      ]),
    ]);
  }

  // ================================================================ entraînement

  Widget _entrainement() {
    final eff = m.effectifDe(m.moi);
    final n = nbSeances(m.niveauClub(m.moi));
    final semaine = [for (var i = 0; i < n; i++) i < c.seances.length ? c.seances[i] : c.theme];
    const petit = TextStyle(fontSize: 12, color: Colors.white60);
    String detail(Seance s) => [
          if (attrsTheme[s]!.isNotEmpty) 'Travaille : ${attrsTheme[s]!.map((a) => nomAttr[a]!.toLowerCase()).join(', ')}.',
          if (effetSeance[s] != null) effetSeance[s]!,
        ].join(' ');
    void programme(Joueur j, Object? v) => setState(() {
          c.travailIndiv.remove(j.id);
          c.programmes.remove(j.id);
          if (v is Attr) c.travailIndiv[j.id] = v;
          if (v is Programme) c.programmes[j.id] = v;
          sauver();
        });
    return ListView(children: [
      carte([
        titre(context, 'Entraînement collectif : ${pluriel(n, 'séance')} par semaine'),
        const Text('Semaines types :', style: TextStyle(fontWeight: FontWeight.bold)),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final e in semainesTypes.entries)
            OutlinedButton(
              onPressed: () => setState(() {
                c.seances = e.value.take(n).toList();
                sauver();
              }),
              child: Text(e.key),
            ),
        ]),
        const SizedBox(height: 6),
        for (var i = 0; i < n; i++) ...[
          ligneReglage(context, 'Séance ${i + 1}', [
            Expanded(
              child: DropdownButton<Seance>(
                isExpanded: true,
                value: semaine[i],
                items: [
                  for (final t in Seance.values) DropdownMenuItem(value: t, child: Text(nomTheme[t]!, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() {
                  c.seances = [...semaine]..[i] = v!;
                  sauver();
                }),
              ),
            ),
          ]),
          Text(detail(semaine[i]), style: petit),
        ],
        const SizedBox(height: 6),
        const Text('Une semaine variée fait mieux progresser que la même séance répétée.', style: petit),
        const SizedBox(height: 8),
        const Text('Intensité', style: TextStyle(fontWeight: FontWeight.bold)),
        SegmentedButton<Intensite>(
          showSelectedIcon: false,
          segments: [for (final i in Intensite.values) ButtonSegment(value: i, label: Text(nomIntensite[i]!))],
          selected: {c.intensite},
          onSelectionChanged: (s) => setState(() {
            c.intensite = s.first;
            sauver();
          }),
        ),
        const SizedBox(height: 4),
        const Text('Plus c\'est intense, plus on progresse… mais plus on se fatigue et on se blesse.', style: petit),
        const SizedBox(height: 8),
        Text('Ton staff : ${c.staff.isEmpty ? 'personne, tu fais tout toi-même' : c.staff.map((s) => '${nomRole[s.role]} (${texteEtoiles(etoilesStaff(s.competence))})').join(', ')}.',
            style: const TextStyle(fontSize: 12)),
      ]),
      carte([
        titre(context, 'Entraînement individuel'),
        const Text('Un programme complet, ou une seule qualité travaillée à fond. Les jeunes et les bosseurs progressent '
            'le plus vite ; après 30 ans, on entretient surtout.', style: petit),
        const Text(legendeFleches, style: petit),
        const SizedBox(height: 4),
        Wrap(spacing: 6, children: [
          OutlinedButton(
            onPressed: () => setState(() {
              for (final j in eff) {
                c.travailIndiv.remove(j.id);
                c.programmes[j.id] = programmeConseille(j);
              }
              sauver();
            }),
            child: const Text('Programmes conseillés pour tous'),
          ),
          OutlinedButton(
            onPressed: () => setState(() {
              c.travailIndiv.clear();
              c.programmes.clear();
              sauver();
            }),
            child: const Text('Tout effacer'),
          ),
        ]),
        for (final j in eff)
          Builder(builder: (context) {
            final prog = c.programmes[j.id];
            final nom = Row(children: [
              SizedBox(width: 42, child: etiquettePoste(j.poste)),
              const SizedBox(width: 4),
              Expanded(child: Lien(() => ouvrirJoueur(context, j), Text('${j.complet} (${j.age} ans)', style: const TextStyle(fontWeight: FontWeight.bold)))),
              SizedBox(width: 42, child: texteCellule('${j.forme}%', couleur: couleurPourcent(j.forme))),
            ]);
            final choix = DropdownButton<Object?>(
              isExpanded: true,
              value: prog ?? c.travailIndiv[j.id],
              items: [
                const DropdownMenuItem(value: null, child: Text('Aucun programme')),
                for (final p in Programme.values)
                  if (programmePossible(p, j) || p == prog)
                    DropdownMenuItem(value: p, child: Text(infoProgramme[p]!.$1, overflow: TextOverflow.ellipsis)),
                for (final a in Attr.values)
                  if (a == c.travailIndiv[j.id] || j.poste == Poste.gb || !attrsGardien.contains(a))
                    DropdownMenuItem(value: a, child: Text('Seulement : ${nomAttr[a]!.toLowerCase()} (${j.v(a)})', overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => programme(j, v),
            );
            final info = prog == null ? null : infoProgramme[prog]!;
            final progres = progresParSemaine(c, j);
            final seul = c.travailIndiv[j.id];
            final vises = [if (seul != null) seul, ...?info?.$2].where(progres.containsKey).toList();
            final autres = progres.keys.where((a) => !vises.contains(a) && j.gain(a) != 0);
            double net(Attr a) => progres[a]!.$1 - progres[a]!.$2;
            Widget effet(String t, Widget f, int gain) => Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('$t ', style: const TextStyle(fontSize: 12)),
                  f,
                  gainSaison(gain),
                ]);
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (ecranEtroit(context)) ...[nom, choix] else Row(children: [Expanded(child: nom), const SizedBox(width: 8), Expanded(child: choix)]),
                if (info != null && info.$3.isNotEmpty) Text(info.$3, style: petit),
                Wrap(spacing: 12, runSpacing: 2, children: [
                  for (final a in vises) effet('${nomAttr[a]!} ${j.v(a)}', fleches(net(a)), j.gain(a)),
                  effet(vises.isEmpty ? 'Ensemble' : 'Le reste',
                      fleches(progres.keys.where((a) => !vises.contains(a)).fold(0.0, (s, a) => s + net(a)) / max(1, progres.length - vises.length)), 0),
                  // Points gagnés ou perdus ailleurs depuis le début de la saison.
                  if (autres.length <= 3)
                    for (final a in autres) effet(nomAttr[a]!, const SizedBox.shrink(), j.gain(a))
                  else
                    effet('${autres.length} autres qualités', const SizedBox.shrink(), autres.fold(0, (s, a) => s + j.gain(a))),
                ]),
              ]),
            );
          }),
      ]),
    ]);
  }

  // ================================================================ staff

  Widget _staff() {
    final niv = m.niveauClub(m.moi);
    final roles = rolesPossibles(niv);
    final candidats = m.staffLibre.where((s) => roles.contains(s.role)).toList()
      ..sort((a, b) => b.competence.compareTo(a.competence));
    return ListView(children: [
      carte([
        titre(context, 'Ton staff'),
        if (roles.isEmpty)
          const Text('À ce niveau, le club n\'a pas les moyens d\'avoir un staff : tu es seul aux commandes. '
              'Monte de division pour attirer sponsors et subventions !'),
        if (roles.isNotEmpty)
          Text('Postes possibles à ce niveau : ${roles.map((r) => nomRole[r]).join(', ')}.',
              style: const TextStyle(fontSize: 12, color: Colors.white60)),
        for (final s in c.staff)
          ListTile(
            dense: true,
            title: Text('${s.complet} — ${nomRole[s.role]}${s.ancienJoueur ? ' (ancien joueur)' : ''}'),
            subtitle: Text('Compétence ${texteEtoiles(etoilesStaff(s.competence))} · ${s.age} ans · '
                '${s.salaire == 0 ? 'bénévole' : '${euros(s.salaire)} par mois'} · ${aideRole[s.role]}'),
            trailing: TextButton(
              onPressed: () async {
                if (await confirmer(context, 'Se séparer de ${s.complet} ?', 'Il quittera le club.', 'Oui')) {
                  setState(() {
                    c.staff.remove(s);
                    m.staffLibre.add(s);
                  });
                  sauver();
                }
              },
              child: const Text('Se séparer'),
            ),
          ),
      ]),
      if (roles.isNotEmpty)
        carte([
          titre(context, 'Candidats disponibles'),
          for (final s in candidats.take(30))
            ListTile(
              dense: true,
              title: Text('${s.complet} — ${nomRole[s.role]}${s.ancienJoueur ? ' (ancien joueur)' : ''}'),
              subtitle: Text('Compétence ${texteEtoiles(etoilesStaff(s.competence))} · ${s.age} ans · '
                  'demande ${salaireStaff(s.competence, niv) == 0 ? 'rien (bénévole)' : '${euros(salaireStaff(s.competence, niv))} par mois'}'),
              trailing: FilledButton(
                onPressed: () => _embaucher(s, niv),
                child: const Text('Embaucher'),
              ),
            ),
        ]),
    ]);
  }

  void _embaucher(Membre s, int niv) async {
    final deja = c.staff.where((x) => x.role == s.role).toList();
    final maxParRole = s.role == Role.recruteur ? 1 + c.palier(Inst.recrutement) ~/ 2 : 1;
    if (deja.length >= maxParRole) {
      await information(context, 'Poste déjà pourvu',
          'Tu as déjà ${pluriel(deja.length, nomRole[s.role]!.toLowerCase())}. Sépare-toi d\'abord de l\'actuel.');
      return;
    }
    s.salaire = salaireStaff(s.competence, niv);
    s.finContrat = m.saison + 2;
    setState(() {
      m.staffLibre.remove(s);
      c.staff.add(s);
    });
    m.message('Nouveau membre du staff', '${s.complet} devient ${nomRole[s.role]!.toLowerCase()}.');
    sauver();
  }

  // ================================================================ club

  Widget _club() {
    final niv = m.niveauClub(m.moi);
    final recettesSponsors = c.sponsors.fold(0, (s, x) => s + x.montant);
    return ListView(children: [
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EcranHistoire())),
          icon: const Icon(Icons.emoji_events, size: 18),
          label: const Text('Histoire du club : records, gloires, palmarès'),
        ),
      ),
      carte([
        titre(context, 'Finances'),
        Text('Trésorerie : ${euros(c.solde)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        Text('Salaires (joueurs et staff) : ${euros(masseSalariale(c))} par mois'),
        Text('Frais de fonctionnement (déplacements, arbitrage, licences) : ${euros(fraisFonctionnement(niv))} par semaine'),
        Text('Partenaires : ${euros(recettesSponsors)} par saison (versés en deux fois)'),
        Text('Subventions attendues : environ ${euros(budgetTypique(niv) * 0.3)} en début de saison'),
        Text('Spectateurs à domicile : environ ${spectateurs(m)} (salle de ${capaciteSalle[c.palier(Inst.salle)]} places), '
            'à ${prixPlace(niv)} € la place'),
        Text('Réputation du club : ${c.reputation}/100'),
        const SizedBox(height: 8),
        Text('Prix de la place : ${c.prixPlace ?? prixPlace(niv)} € (conseillé : ${prixPlace(niv)} €)'),
        Slider(
          value: (c.prixPlace ?? prixPlace(niv)).toDouble(),
          min: 0,
          max: prixPlace(niv) * 3.0,
          divisions: prixPlace(niv) * 3,
          onChanged: (v) => setState(() => c.prixPlace = v.round()),
          onChangeEnd: (_) => sauver(),
        ),
      ]),
      carte([
        titre(context, 'Partenaires'),
        Text('Emplois proposés par les partenaires : ${c.emploisDisponibles} (${emploisLibres(m)} encore libres). '
            'Indispensable pour faire venir un joueur amateur qui habite loin.',
            style: const TextStyle(fontSize: 12, color: Colors.white60)),
        for (final s in c.sponsors)
          ListTile(
            dense: true,
            title: Text(s.nom),
            subtitle: Text('${euros(s.montant)} par saison · jusqu\'en ${s.finSaison + 1}'
                '${s.emplois > 0 ? ' · ${pluriel(s.emplois, 'emploi')} à proposer' : ''}'),
          ),
      ]),
      carte([
        titre(context, 'Installations'),
        if (c.chantier != null)
          Text('Travaux en cours : ${nomInst[Inst.values[c.chantier!.$1]]} (palier ${c.chantier!.$2}), '
              'encore ${pluriel(c.chantier!.$3, 'semaine')}.',
              style: const TextStyle(color: Colors.amber)),
        for (final i in Inst.values) _installation(i, niv),
      ]),
      if (m.historique.isNotEmpty)
        carte([
          titre(context, 'Historique du handball français'),
          for (final h in m.historique.reversed.take(60)) TexteLie(h, style: const TextStyle(fontSize: 13)),
        ]),
    ]);
  }

  Widget _installation(Inst i, int niv) {
    final p = c.palier(i);
    final suivant = p + 1;
    final possible = suivant <= 5 && niv <= niveauRequis(i, suivant);
    final cout = coutInst(i, suivant);
    return ListTile(
      dense: true,
      title: Text('${nomInst[i]} — palier $p/5'),
      subtitle: Text('${aideInst[i]}'
          '${suivant > 5 ? '' : possible ? ' Palier suivant : ${euros(cout)}, ${pluriel(4 + suivant * 2, 'semaine')} de travaux.' : ' Palier suivant possible à partir d\'un niveau plus élevé.'}'),
      trailing: suivant <= 5
          ? FilledButton(
              onPressed: possible && c.chantier == null && c.solde >= cout
                  ? () async {
                      if (await confirmer(context, 'Lancer les travaux ?',
                          '${nomInst[i]} au palier $suivant pour ${euros(cout)}.', 'Construire')) {
                        setState(() {
                          c.solde -= cout;
                          c.chantier = (i.index, suivant, 4 + suivant * 2);
                        });
                        sauver();
                      }
                    }
                  : null,
              child: const Text('Construire'),
            )
          : null,
    );
  }

  // ================================================================ compétitions

  int? _divVue, _pouleVue;

  Widget _competitions() {
    final (dMoi, pMoi) = m.place[m.monEquipe]!;
    final d = _divVue ?? dMoi;
    var pIdx = (_pouleVue ?? (d == dMoi ? pMoi : 0)).clamp(0, m.divisions[d].poules.length - 1);
    if (!m.active(d, pIdx)) {
      pIdx = List.generate(m.divisions[d].poules.length, (i) => i).firstWhere((i) => m.active(d, i), orElse: () => pIdx);
    }
    final div = m.divisions[d];
    final p = div.poules[pIdx];
    final cl = m.classement(p);
    final ordre = List.generate(m.divisions.length, (i) => i)
        .where((i) => m.actives.any((x) => x.$1 == i))
        .toList()
      ..sort((a, b) {
        final x = m.divisions[a], y = m.divisions[b];
        return x.niveau != y.niveau ? x.niveau.compareTo(y.niveau) : m.nomZone(x).compareTo(m.nomZone(y));
      });
    // Meilleurs buteurs (des effectifs connus de la poule).
    final buteurs = <(Joueur, Club)>[];
    for (final e in p.equipes) {
      final club = m.clubs[m.equipes[e].club];
      if (m.equipes[e].numero != 1) continue;
      for (final j in club.effectif ?? <Joueur>[]) {
        if (j.buts > 0) buteurs.add((j, club));
      }
    }
    buteurs.sort((a, b) => b.$1.buts.compareTo(a.$1.buts));
    const gras = TextStyle(fontWeight: FontWeight.bold);
    return ListView(children: [
      Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
        DropdownButton<int>(
          value: d,
          isExpanded: ecranEtroit(context),
          items: [
            for (final i in ordre)
              DropdownMenuItem(value: i, child: Text('${m.divisions[i].niveau}. ${m.divisions[i].nom} — ${m.nomZone(m.divisions[i])}',
                  overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => setState(() {
            _divVue = v;
            _pouleVue = 0;
          }),
        ),
        if (div.poules.length > 1)
          DropdownButton<int>(
            value: pIdx,
            items: [
              for (var i = 0; i < div.poules.length; i++)
                if (m.active(d, i)) DropdownMenuItem(value: i, child: Text(div.poules[i].nom)),
            ],
            onChanged: (v) => setState(() => _pouleVue = v),
          ),
        TextButton(
          onPressed: () => setState(() {
            _divVue = null;
            _pouleVue = null;
          }),
          child: const Text('Ma poule'),
        ),
      ]),
      const Text('Seules les poules de ton secteur (ta division et celles au-dessus que tu peux atteindre) sont jouées.',
          style: TextStyle(fontSize: 12, color: Colors.white54)),
      carte([
        Row(children: [
          const SizedBox(width: 28),
          Expanded(child: Text('Équipe', style: gras)),
          const SizedBox(width: 30, child: Text('J', style: gras, textAlign: TextAlign.right)),
          if (!ecranEtroit(context)) const SizedBox(width: 30, child: Text('G', style: gras, textAlign: TextAlign.right)),
          if (!ecranEtroit(context)) const SizedBox(width: 30, child: Text('N', style: gras, textAlign: TextAlign.right)),
          if (!ecranEtroit(context)) const SizedBox(width: 30, child: Text('P', style: gras, textAlign: TextAlign.right)),
          const SizedBox(width: 50, child: Text('Diff.', style: gras, textAlign: TextAlign.right)),
          const SizedBox(width: 40, child: Text('Pts', style: gras, textAlign: TextAlign.right)),
        ]),
        const Divider(),
        for (var i = 0; i < cl.length; i++)
          Container(
            color: cl[i].equipe == m.monEquipe ? Colors.amber.withValues(alpha: 0.15) : null,
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              SizedBox(width: 28, child: Text('${i + 1}')),
              Expanded(child: Lien.equipe(context, m, cl[i].equipe, Text(m.nomEquipe(cl[i].equipe)))),
              SizedBox(width: 30, child: Text('${cl[i].j}', textAlign: TextAlign.right)),
              if (!ecranEtroit(context)) SizedBox(width: 30, child: Text('${cl[i].g}', textAlign: TextAlign.right)),
              if (!ecranEtroit(context)) SizedBox(width: 30, child: Text('${cl[i].n}', textAlign: TextAlign.right)),
              if (!ecranEtroit(context)) SizedBox(width: 30, child: Text('${cl[i].p}', textAlign: TextAlign.right)),
              SizedBox(width: 50, child: Text('${cl[i].diff > 0 ? '+' : ''}${cl[i].diff}', textAlign: TextAlign.right)),
              SizedBox(width: 40, child: Text('${cl[i].pts}', textAlign: TextAlign.right, style: gras)),
            ]),
          ),
        const SizedBox(height: 6),
        Text(estPro(div.niveau) ? 'Victoire 2 points, nul 1, défaite 0.' : 'Barème FFHB : victoire 3 points, nul 2, défaite 1.',
            style: const TextStyle(fontSize: 12, color: Colors.white54)),
      ]),
      _coupe(),
      for (final ce in m.europe) _coupeEurope(ce),
      if (buteurs.isNotEmpty)
        carte([
          titre(context, 'Meilleurs buteurs'),
          for (final (j, cl) in buteurs.take(10))
            TexteLie('${j.complet} (${cl.nom}) : ${j.buts} buts en ${j.matchs} matchs', joueurs: [j]),
        ]),
      for (final (t, unite, f) in <(String, String, num Function(Joueur))>[
        ('Meilleurs passeurs', 'passes décisives', (j) => j.detail.passes),
        ('Meilleurs gardiens', 'arrêts', (j) => j.detail.arrets),
        ('Meilleures évaluations', 'par match', (j) => j.detail.matchs * 2 >= m.semaine ? j.detail.evaluation : 0),
      ])
        if (buteurs.any((x) => x.$1.detail.matchs > 0)) _palmaresJoueurs(p, t, unite, f),
    ]);
  }

  Widget _coupe() {
    final cp = m.coupe;
    if (cp == null) return const SizedBox.shrink();
    final dedans = cp.restants.contains(m.monEquipe);
    final semaines = semainesCoupe(m, nbToursCoupe(nouvelleCoupe(m).restants.length));
    final prochain = cp.tour < semaines.length ? semaines[cp.tour] : null;
    final mesMatchs = [for (final t in cp.tours) ...t.where((x) => x.concerne(m.monEquipe))];
    return carte([
      titre(context, 'Coupe de France'),
      TexteLie(cp.restants.length == 1
          ? 'Vainqueur : ${m.nomEquipe(cp.restants.first)}'
          : dedans
              ? 'Ton équipe est encore en course (${cp.restants.length} équipes qualifiées).'
                  '${prochain != null ? ' Prochain tour le ${dateLongue(dateCoupe(m, prochain, Competition.coupe))}.' : ''}'
              : 'Ton équipe est éliminée. ${cp.restants.length} équipes encore en course.'),
      for (final x in mesMatchs) _ligneResultat(x),
      if (cp.tours.isNotEmpty && cp.tours.last.length <= 8) ...[
        const SizedBox(height: 6),
        Text('Dernier tour :', style: const TextStyle(fontWeight: FontWeight.bold)),
        for (final x in cp.tours.last) _ligneResultat(x),
      ],
    ]);
  }

  Widget _coupeEurope(CoupeEurope ce) {
    final moi = m.monEquipe;
    final engage = ce.groupes.any((g) => g.contains(moi)) || ce.restants.contains(moi) ||
        ce.tours.any((t) => t.any((x) => x.concerne(moi)));
    final dedans = ce.restants.contains(moi);
    final mesMatchs = [
      for (final t in ce.matchsGroupes) ...t.where((x) => x.concerne(moi)),
      for (final t in ce.tours) ...t.where((x) => x.concerne(moi)),
    ];
    final ic = m.europe.indexOf(ce);
    final dates = semainesEurope(m, ic);
    final prochaine = ce.restants.length >= 2 && ce.etape < dates.length ? dates[ce.etape] : null;
    final maPoule = ce.groupes.indexWhere((g) => g.contains(moi));
    const gras = TextStyle(fontWeight: FontWeight.bold);
    Widget tableau(int gi) {
      final cl = classementPouleEurope(ce, gi);
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Poule ${lettresPoules[gi]}', style: gras),
        for (var i = 0; i < cl.length; i++)
          Row(children: [
            SizedBox(width: 22, child: Text('${i + 1}')),
            Expanded(
                child: Lien.equipe(context, m, cl[i].$1, Text(m.nomEquipe(cl[i].$1),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight: cl[i].$1 == moi ? FontWeight.bold : null,
                        color: i < 2 && ce.etape >= 6 ? Colors.greenAccent : null)))),
            SizedBox(width: 28, child: Text('${cl[i].$5}', textAlign: TextAlign.right)),
            SizedBox(width: 44, child: Text('${cl[i].$3 > 0 ? '+' : ''}${cl[i].$3}', textAlign: TextAlign.right)),
            SizedBox(width: 34, child: Text('${cl[i].$2}', textAlign: TextAlign.right, style: gras)),
          ]),
        const SizedBox(height: 6),
      ]);
    }

    return carte([
      titre(context, ce.nom),
      TexteLie(ce.restants.length == 1
          ? 'Vainqueur : ${m.nomEquipe(ce.restants.first)}'
          : ce.enPoules
              ? 'Phase de poules : journée ${ce.etape} sur 6. Les deux premiers de chaque poule vont en quarts.'
              : '${ce.restants.length} équipes encore en course${dedans ? ', dont la tienne !' : '.'}'),
      if (prochaine != null && (dedans || !engage))
        Text('Prochaine date : ${dateLongue(dateCoupe(m, prochaine, Competition.europe))}${ce.retour ? ' (matchs retour)' : ''}.',
            style: const TextStyle(fontSize: 12, color: Colors.white70)),
      const SizedBox(height: 6),
      if (maPoule >= 0) tableau(maPoule),
      if (mesMatchs.isNotEmpty) ...[
        const Text('Tes matchs :', style: gras),
        for (final x in mesMatchs) _ligneResultat(x),
      ],
      if (ce.groupes.isNotEmpty)
        ExpansionTile(
          title: const Text('Toutes les poules'),
          tilePadding: EdgeInsets.zero,
          children: [for (var gi = 0; gi < ce.groupes.length; gi++) if (gi != maPoule) tableau(gi)],
        ),
      if (ce.tours.isNotEmpty) ...[
        const SizedBox(height: 6),
        const Text('Dernière manche :', style: gras),
        for (final x in ce.tours.last) _ligneResultat(x),
      ] else if (ce.groupes.isEmpty)
        TexteLie('Engagés : ${ce.restants.map((e) => m.nomEquipe(e)).join(', ')}', style: const TextStyle(fontSize: 12)),
    ]);
  }
}

// ================================================================== recrutement

class Recrutement extends StatefulWidget {
  final VoidCallback maj;
  const Recrutement({super.key, required this.maj});
  @override
  State<Recrutement> createState() => _RecrutementState();
}

class _RecrutementState extends State<Recrutement> {
  Poste? poste;
  int zone = 0; // 0 libres, 1 ma ligue, 2 mon comité, 3 toute la France, 4 liste de suivi
  int ligueMission = 0;
  int ageMax = 40;
  final _tri = TriTableau();
  List<(Joueur, Club?)>? resultats;
  Monde get m => Jeu.monde!;

  void _chercher() {
    final c = m.monClub;
    if (zone == 4) {
      setState(() => resultats = listeDeSuivi(m));
      return;
    }
    var res = rechercher(m,
        poste: poste,
        ligue: zone == 1 || zone == 2 ? c.ligue : null,
        ageMax: ageMax,
        libresSeulement: zone == 0,
        etrangers: zone == 5 ? true : (zone == 3 ? false : null),
        niveauMax: zone == 3 ? max(1, m.niveauClub(m.moi) - 3) : null);
    if (zone == 2) res = res.where((x) => x.$2 == null || x.$2!.comite == c.comite).toList();
    res.sort((a, b) => b.$1.note.compareTo(a.$1.note));
    setState(() => resultats = res.take(200).toList());
  }

  @override
  Widget build(BuildContext context) {
    final c = m.monClub;
    final niv = m.niveauClub(m.moi);
    return LayoutBuilder(builder: (context, bc) {
    int km(Joueur j) => distanceKm(domicile(m, j).$1, domicile(m, j).$2, c.lat, c.lon).round();
    final (entete, lignes) = tableau<(Joueur, Club?)>(
      largeur: bc.maxWidth,
      tri: _tri,
      maj: () => setState(() {}),
      lignes: resultats ?? const [],
      toucher: (x) => _ouvrir(x.$1),
      colonnes: [
        Colonne('Poste', 'Poste', 42, 0, (x) => etiquettePoste(x.$1.poste), cle: (x) => x.$1.poste.index, decroissant: false),
        Colonne('Nom', 'Nom du joueur', 130, 0,
            (x) => Padding(padding: const EdgeInsets.only(left: 4), child: texteCellule(x.$1.complet, gras: true, align: TextAlign.left)),
            cle: (x) => x.$1.nom, decroissant: false, souple: true),
        Colonne('Âge', 'Âge', 32, 0, (x) => texteCellule('${x.$1.age}'), cle: (x) => x.$1.age, decroissant: false),
        Colonne('Niveau', 'Niveau estimé (contours gris : incertain)', 68, 0,
            (x) => Center(child: etoilesJoueur(x.$1.note, flou: flou(m, x.$1), taille: 12.5)), cle: (x) => x.$1.noteEntiere),
        Colonne('Moy.', 'Note moyenne des matchs de la saison, sur 10', 38, 4,
            (x) => celluleMoyenne(x.$1.noteMoyenne, x.$1.matchs > 0), cle: (x) => x.$1.noteMoyenne),
        Colonne('Buts', 'Buts de la saison', 40, 5, (x) => texteCellule('${x.$1.buts}'), cle: (x) => x.$1.buts),
        Colonne('Km', 'Distance de ton club', 44, 1, (x) => texteCellule('${km(x.$1)}'), cle: (x) => km(x.$1), decroissant: false),
        Colonne('Div.', 'Niveau du club (1 = élite)', 34, 3, (x) => texteCellule(x.$2 == null ? '-' : '${m.niveauClub(x.$2!.idx)}')),
        Colonne('Club', 'Club actuel', 150, 2,
            (x) {
              final t = texteCellule(x.$2?.nom ?? 'Sans club', couleur: Colors.white70, align: TextAlign.left);
              return x.$2 == null ? t : Lien(() => ouvrirClub(context, x.$2!.idx), t);
            },
            cle: (x) => x.$2?.nom ?? '', decroissant: false, souple: true),
      ],
    );
    return enTeteEtListe(context, [
      Text(
          pleinTemps(niv)
              ? 'Tes joueurs sont salariés : ils peuvent venir de toute la France.'
              : 'Tes joueurs sont amateurs : au-delà de ${distanceSansEmploi.round()} km, il faudra leur trouver un emploi '
                  '(${emploisLibres(m)} emploi(s) disponible(s) chez tes partenaires).',
          style: const TextStyle(fontSize: 12, color: Colors.white70)),
      Text(texteFenetre(m), style: const TextStyle(fontSize: 12, color: Colors.white70)),
      if (m.annonces.isNotEmpty)
        ExpansionTile(
          initiallyExpanded: true,
          tilePadding: EdgeInsets.zero,
          title: Text('Petites annonces : ${m.annonces.length} joueur(s) arrivent dans la région et cherchent un club'),
          children: [
            for (final a in m.annonces)
              ListTile(
                dense: true,
                title: Text('${a.j.complet} — ${nomPoste[a.j.poste]}, ${a.j.age} ans'),
                subtitle: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  etoilesJoueur(a.j.note, flou: flou(m, a.j)),
                  Text('${a.raison} (encore ${pluriel(a.semainesRestantes, 'semaine')})'),
                ]),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => FicheJoueur(a.j)));
                  await Jeu.sauver();
                  widget.maj();
                  if (mounted) setState(() {});
                },
              ),
          ],
        ),
      if (c.staffDe(Role.recruteur) != null)
        Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(m.mission != null
              ? 'Ton recruteur observe la ligue ${m.nomsLigues[m.mission!.$1]} (encore ${pluriel(m.mission!.$2, 'semaine')}).'
              : 'Envoyer ton recruteur observer :'),
          if (m.mission == null) ...[
            DropdownButton<int>(
              value: ligueMission,
              items: [for (var i = 0; i < m.nomsLigues.length; i++) DropdownMenuItem(value: i, child: Text(m.nomsLigues[i]))],
              onChanged: (v) => setState(() => ligueMission = v!),
            ),
            OutlinedButton(
              onPressed: () => setState(() {
                final rec = c.staffDe(Role.recruteur)!;
                m.mission = (ligueMission, (5 - rec.competence ~/ 6).clamp(2, 5));
                Jeu.sauver();
              }),
              child: const Text('Partir en mission'),
            ),
          ],
        ]),
      const SizedBox(height: 6),
      Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        DropdownButton<Poste?>(
          value: poste,
          hint: const Text('Tous les postes'),
          items: [
            const DropdownMenuItem(value: null, child: Text('Tous les postes')),
            for (final p in ordrePostes) DropdownMenuItem(value: p, child: Text(nomPoste[p]!)),
          ],
          onChanged: (v) => setState(() => poste = v),
        ),
        DropdownButton<int>(
          value: zone,
          items: const [
            DropdownMenuItem(value: 0, child: Text('Joueurs libres')),
            DropdownMenuItem(value: 1, child: Text('Clubs de ma ligue')),
            DropdownMenuItem(value: 2, child: Text('Clubs de mon comité')),
            DropdownMenuItem(value: 3, child: Text('Toute la France (niveau proche)')),
            DropdownMenuItem(value: 4, child: Text('Ma liste de suivi')),
            DropdownMenuItem(value: 5, child: Text('Championnats étrangers (pros)')),
          ],
          onChanged: (v) => setState(() => zone = v!),
        ),
        DropdownButton<int>(
          value: ageMax,
          items: [for (final a in [21, 25, 30, 40]) DropdownMenuItem(value: a, child: Text('$a ans max'))],
          onChanged: (v) => setState(() => ageMax = v!),
        ),
        FilledButton.icon(onPressed: _chercher, icon: const Icon(Icons.search), label: const Text('Chercher')),
        Text('Contours gris : niveau incertain. Précision de tes observateurs : ${['parfaite', 'bonne', 'moyenne', 'faible'][niveauFlou(m)]}',
            style: const TextStyle(fontSize: 12, color: Colors.white54)),
      ]),
      const SizedBox(height: 6),
      if (resultats != null) ...[
        Text('${resultats!.length} joueurs (les 200 meilleurs affichés)'),
        entete,
      ],
    ], lignes);
    });
  }

  Future<void> _ouvrir(Joueur j) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => FicheJoueur(j)));
    await Jeu.sauver();
    widget.maj();
    if (mounted) setState(() {});
  }
}
