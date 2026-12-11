// Fiche d'un joueur : caractéristiques, personnalité, état, contrat, et actions.
import 'package:flutter/material.dart';
import '../etat.dart';
import '../modele/joueur.dart';
import '../modele/club.dart';
import '../modele/monde.dart';
import '../modele/transferts.dart';
import '../modele/vie.dart';
import '../modele/carriere.dart';
import '../modele/jeunes.dart' show renvoyerEnJeunes;
import '../orientation.dart';
import 'commun.dart';
import 'edition.dart';
import 'liens.dart';
import 'stats.dart';

class FicheJoueur extends StatefulWidget {
  final Joueur j;
  final bool consultation; // ouverte pendant un match : rien à modifier
  const FicheJoueur(this.j, {super.key, this.consultation = false});
  @override
  State<FicheJoueur> createState() => _FicheJoueurState();
}

class _FicheJoueurState extends State<FicheJoueur> {
  Joueur get j => widget.j;
  Monde get m => Jeu.monde!;
  bool get chezMoi => !widget.consultation && _aMoi;
  bool get _aMoi => m.monClub.effectif?.contains(j) ?? false;

  @override
  Widget build(BuildContext context) {
    final club = clubDe(m, j);
    final f = flou(m, j);
    final connaitPerso = _aMoi || f <= 1;
    final estimPot = _potentielEstime();
    return Scaffold(
      appBar: AppBar(
        title: ecranEtroit(context)
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text(j.complet, style: const TextStyle(fontSize: 20))),
                Text(nomPoste[j.poste]!, style: const TextStyle(fontSize: 14, color: Colors.white70)),
              ])
            : Text('${j.complet} — ${nomPoste[j.poste]}'),
        actions: [
          const BoutonRotation(),
          if (!widget.consultation && m.modeEdition) IconButton(
            tooltip: 'Mode édition',
            icon: const Icon(Icons.edit),
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => EditionJoueur(j)));
              setState(() {});
            },
          ),
        ],
      ),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(14), children: [
        carte([
          Wrap(spacing: 24, runSpacing: 8, children: [
            if (club != null)
              _infoW('Club', Lien(() => ouvrirClub(context, club.idx, consultation: widget.consultation),
                  Text(club.nom, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: couleurLien))))
            else if (!widget.consultation)
              _info('Club', 'Sans club'),
            _info('Âge', '${j.age} ans'),
            _info('Né le', j.dateNaissance),
            _info('Nationalité', j.nomPays),
            _info('Taille', '${(j.taille / 100).toStringAsFixed(2).replaceAll('.', ',')} m'),
            _info('Poids', '${j.poids} kg'),
            _info('Numéro', '${j.numero}'),
            _infoW('Niveau', etoilesJoueur(j.note, flou: f, taille: 18)),
            _infoW('Potentiel estimé', etoiles(estimPot.$1, max: estimPot.$2, taille: 18)),
            _info('Personnalité', connaitPerso ? j.infoP.nom : '?'),
            if (j.parcours != null) _info('Parcours', j.parcours!),
            _info('Latéralité', nomLateralite[j.lateralite]!),
          ]),
          const SizedBox(height: 6),
          const Text(legendeEtoiles, style: TextStyle(fontSize: 11, color: Colors.white54)),
          if (connaitPerso) ...[
            const SizedBox(height: 6),
            Text(j.infoP.description, style: const TextStyle(fontSize: 12, color: Colors.white70)),
            if (j.desinteret != null)
              Text('Il traîne un peu des pieds dès qu\'on parle de ${nomDesinteret[j.desinteret]}.',
                  style: const TextStyle(fontSize: 12, color: Colors.orangeAccent)),
          ],
          const SizedBox(height: 10),
          Row(children: [
            const SizedBox(width: 60, child: Text('Forme')),
            SizedBox(width: ecranEtroit(context) ? 130 : 180, child: BarreForme(j.forme)),
            const SizedBox(width: 20),
            const Text('Moral '),
            iconeMoral(j.moral),
          ]),
          if (j.blessure != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Blessé : ${statutBlessure(j)}', style: const TextStyle(color: Colors.redAccent)),
            ),
          if (j.zoneFragile != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Blessures à répétition : zone fragile (${zonesCorps[j.zoneFragile!]}). Risque de rechute accru.',
                  style: const TextStyle(color: Colors.orangeAccent)),
            ),
          const SizedBox(height: 6),
          if (club != null || !widget.consultation) Text(club == null
              ? 'Libre, sans contrat${chezMoi ? '' : ' (demanderait ${euros(salaireDemande(m, j))} par mois chez toi)'}'
              : j.salaire == 0
              ? 'Amateur (licencié, sans salaire)'
              : 'Salaire : ${euros(j.salaire)} par mois · contrat jusqu\'en ${j.finContrat + 1}'),
          if (chezMoi && j.emploi)
            Text('Travail trouvé par le club${j.employeur == null ? '' : ' : ${nomEmployeur(j.employeur!)}'}'),
          Text('Cette saison : ${j.matchs} matchs, ${j.buts} buts'
              '${j.poste == Poste.gb ? ', ${j.arrets} arrêts' : ''}'
              '${j.matchs > 0 ? ', note moyenne ${j.noteMoyenne.toStringAsFixed(1)}' : ''} · '
              'carrière : ${j.carriereMatchs} matchs, ${j.carriereButs} buts'),
        ]),
        if (chezMoi) _tempsDeJeu(),
        if (j.detail.matchs > 0) _statsSaison(),
        LayoutBuilder(builder: (_, bc) {
          final progres = chezMoi ? progresParSemaine(m.monClub, j) : const <Attr, (double, double)>{};
          final groupes = Groupe.values.where((g) => g != Groupe.gardien || j.poste == Poste.gb).toList();
          final colonnes = bc.maxWidth > 1000 ? groupes.length : bc.maxWidth > 600 ? 3 : 2;
          return Wrap(children: [
            for (final g in groupes)
              SizedBox(
                width: bc.maxWidth / colonnes - 1,
                child: carte([
                  titre(context, nomGroupe[g]!),
                  for (final a in Attr.values.where((a) => groupeDe(a) == g))
                    Row(children: [
                      Expanded(child: Text(nomAttr[a]!, style: const TextStyle(fontSize: 13))),
                      if (progres[a] != null) ...[fleches(progres[a]!.$1 - progres[a]!.$2), gainSaison(j.gain(a)), const SizedBox(width: 5)],
                      Text(valeur(j.v(a), f),
                          style: TextStyle(fontWeight: FontWeight.bold, color: f == 0 ? couleurValeur(j.v(a)) : null)),
                    ]),
                ]),
              ),
          ]);
        }),
        if (chezMoi)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: Text(legendeFleches, style: TextStyle(fontSize: 11, color: Colors.white54)),
          ),
        carte([
          titre(context, 'Niveau à chaque poste'),
          Wrap(spacing: 16, runSpacing: 4, children: [
            for (final p in tousPostes)
              Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(width: 34, child: Text(abrPoste[p]!)),
                etoilesJoueur(j.noteA(p), flou: f),
                if (p != j.poste && j.familiarite(p) > 10) Text(' (habitude ${j.familiarite(p)} %)'),
              ]),
          ]),
          if (chezMoi) ...[
            const SizedBox(height: 8),
            Row(children: [
              const Text('Apprendre un autre poste : '),
              DropdownButton<Poste?>(
                value: m.monClub.formationPoste[j.id],
                items: [
                  const DropdownMenuItem(value: null, child: Text('Non')),
                  for (final p in tousPostes.where((p) => p != j.poste && (p == Poste.gb) == (j.poste == Poste.gb)))
                    DropdownMenuItem(value: p, child: Text(nomPoste[p]!)),
                ],
                onChanged: (p) => setState(() {
                  if (p == null) {
                    m.monClub.formationPoste.remove(j.id);
                  } else {
                    m.monClub.formationPoste[j.id] = p;
                  }
                }),
              ),
            ]),
            for (final p in tousPostes.where((p) => p != j.poste && j.familiarite(p) >= 80))
              TextButton(
                onPressed: () => setState(() {
                  j.postesAppris[j.poste] = 100;
                  j.poste = p;
                }),
                child: Text('Faire de « ${nomPoste[p]} » son poste principal'),
              ),
          ],
        ]),
        if (!widget.consultation) carte([titre(context, 'Actions'), ..._actions()]),
      ])),
    );
  }

  Widget _info(String t, String v) => _infoW(t, Text(v, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)));

  Widget _infoW(String t, Widget v) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: const TextStyle(fontSize: 11, color: Colors.white54)),
        v,
      ]);

  // Le potentiel n'est qu'une estimation de l'adjoint (ou des recruteurs).
  (double, double) _potentielEstime() {
    final c = m.monClub;
    final juge = _aMoi ? c.effet(Role.adjoint) : (m.cellule.connus.containsKey(j.id) ? 0.7 : 0.2);
    final marge = (3 - juge * 3).round();
    final p = j.potentiel;
    return (etoilesNiveau(p - marge), etoilesNiveau(p + marge));
  }

  Widget _statsSaison() {
    final d = j.detail;
    String parMatch(num v) => (v / d.matchs).toStringAsFixed(1).replaceAll('.', ',');
    return carte([
      titre(context, 'Statistiques de la saison${d.matchs < j.matchs ? ' (${d.matchs} derniers matchs)' : ''}'),
      Wrap(spacing: 22, runSpacing: 8, children: [
        _info('Note moyenne', j.noteMoyenne.toStringAsFixed(1)),
        _info('Évaluation', d.evaluation.toStringAsFixed(1)),
        _info('Minutes / match', parMatch(d.minutes)),
        if (j.poste == Poste.gb) ...[
          _info('Arrêts', '${d.arrets} (${pourcent(d.arrets, d.subis)})'),
          _info('Arrêts / match', parMatch(d.arrets)),
        ],
        _info('Buts / tirs', '${d.buts}/${d.tirs} (${pourcent(d.buts, d.tirs)})'),
        _info('Buts / match', parMatch(d.buts)),
        _info(j.poste == Poste.gb ? 'Jets de 7 m arrêtés' : 'Jets de 7 m', texte7m(j, d)),
        _info('Passes décisives', '${d.passes} (${parMatch(d.passes)} / match)'),
        _info('Pertes de balle', '${d.pertes} (${parMatch(d.pertes)} / match)'),
        _info('Interceptions', '${d.interceptions}'),
        _info('Tirs contrés', '${d.contres}'),
        _info('Jaunes', '${d.jaunes}'),
        _info('Exclusions', '${d.deux}'),
        _info('Rouges', '${d.rouges}'),
      ]),
    ]);
  }

  Poste? _posteDouble; // poste où ce joueur entre en relais

  // Titulaire ou relais, et part du temps de jeu, sans passer par l'onglet Tactique.
  Widget _tempsDeJeu() {
    final c = m.monClub;
    final terrain = campDe(m, m.moi).terrain;
    final monPoste = terrain.entries.where((e) => e.value == j).firstOrNull?.key;
    final choisi = c.titulaires.contains(j.id);
    final p = monPoste ??
        _posteDouble ??
        c.partage.entries.where((e) => e.value.$1 == j.id).firstOrNull?.key ??
        (j.poste == Poste.def ? Poste.piv : j.poste);
    final tit = terrain[p];
    final v = c.partage[p];
    // Relais possibles, les meilleurs à ce poste d'abord.
    final autres = c.effectif!
        .where((x) => x != tit && x.disponible && !x.reserve && (x.poste == Poste.gb) == (p == Poste.gb))
        .toList()
      ..sort((a, b) => b.noteA(p).compareTo(a.noteA(p)));
    final libres = autres.where((x) => !terrain.values.contains(x)).toList();
    final dbl = autres.where((x) => x.id == v?.$1).firstOrNull;
    final titulaire = monPoste != null;
    final partage = dbl != null && (titulaire || dbl == j);
    final maPart = !partage ? null : titulaire ? v!.$2 : 100 - v!.$2;
    final parts = {if (titulaire) ...[90, 80, 70, 60, 50] else ...[10, 20, 30, 40, 50], if (maPart != null) maPart}.toList()..sort();

    void regler(int? part) => setState(() {
          if (part == null) {
            c.partage.remove(p);
          } else if (titulaire) {
            final d = dbl ?? libres.firstOrNull;
            if (d != null) partagerTemps(m, p, j, d, part);
          } else if (tit != null) {
            partagerTemps(m, p, tit, j, 100 - part);
          }
        });

    const petit = TextStyle(fontSize: 13, color: Colors.white70);
    final absent = !j.disponible ? 'Blessé : il ne peut pas jouer.' : j.reserve ? 'Il joue avec la réserve.' : null;
    return carte([
      titre(context, 'Temps de jeu'),
      if (j.poste != Poste.def)
        FilterChip(
          label: const Text('Titulaire à son poste'),
          selected: choisi,
          showCheckmark: true,
          checkmarkColor: Colors.greenAccent,
          onSelected: absent != null && !choisi
              ? null
              : (oui) => setState(() => oui ? nommerTitulaire(m, j) : c.titulaires.remove(j.id)),
        ),
      if (absent != null)
        Text(absent, style: petit)
      else ...[
        if (titulaire && !choisi) const Text('Aligné par le staff pour l\'instant (choix automatique).', style: petit),
        if (!titulaire)
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
            const Text('En relais au poste :'),
            DropdownButton<Poste>(
              value: p,
              items: [
                for (final x in ordrePostes.where((x) => (x == Poste.gb) == (j.poste == Poste.gb)))
                  DropdownMenuItem(value: x, child: Text(nomPoste[x]!)),
              ],
              onChanged: (x) => setState(() => _posteDouble = x),
            ),
            if (tit != null) TexteLie('avec ${tit.court}', style: petit, joueurs: c.effectif!),
          ]),
        const SizedBox(height: 4),
        Text('Part du match pour ${j.court} :'),
        Wrap(spacing: 6, runSpacing: 2, children: [
          ChoiceChip(
            label: const Text('Auto'),
            selected: !partage,
            onSelected: partage ? (_) => regler(null) : null,
          ),
          for (final x in parts)
            ChoiceChip(
              label: Text('$x %'),
              selected: maPart == x,
              onSelected: (titulaire ? (dbl ?? libres.firstOrNull) : tit) == null ? null : (_) => regler(x),
            ),
        ]),
        if (titulaire && partage)
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
            Text('Relais (${100 - maPart!} %) :'),
            DropdownButton<int>(
              value: dbl.id,
              items: [
                for (final x in autres)
                  DropdownMenuItem(value: x.id, child: Text('${x.court} (${abrPoste[x.poste]}, ${texteEtoiles(etoilesNiveau(x.noteA(p)))})')),
              ],
              onChanged: (id) => setState(() => partagerTemps(m, p, j, autres.firstWhere((x) => x.id == id), maPart)),
            ),
          ]),
        if (!titulaire && partage && tit != null)
          TexteLie('${tit.court} joue le début de chaque mi-temps (${100 - maPart!} %), ${j.court} la fin.', style: petit, joueurs: c.effectif!),
        if (!titulaire && dbl != null && dbl != j)
          TexteLie('Relais actuel à ce poste : ${dbl.court}. Choisir une part le remplace.', style: petit, joueurs: c.effectif!),
        if (!partage) const Text('Auto : le staff fait les changements selon la fatigue.', style: petit),
      ],
    ]);
  }

  List<Widget> _actions() {
    final c = m.monClub;
    if (!chezMoi) {
      return [
        Wrap(spacing: 10, runSpacing: 8, children: [
          FilledButton.icon(
            onPressed: _offre,
            icon: const Icon(Icons.handshake),
            label: const Text('Faire une proposition'),
          ),
          OutlinedButton.icon(
            onPressed: () => setState(() {
              if (!m.suivis.remove(j.id)) {
                m.suivis.add(j.id);
                final club = clubDe(m, j);
                if (club != null) toucher(m, club); // sinon le suivi se perdrait au prochain lancement
              }
            }),
            icon: Icon(m.suivis.contains(j.id) ? Icons.visibility_off : Icons.visibility),
            label: Text(m.suivis.contains(j.id) ? 'Ne plus suivre' : 'Suivre ce joueur'),
          ),
        ]),
        if (!m.suivis.contains(j.id) && flou(m, j) > 0)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('En le suivant, tu le connais un peu mieux. Pour en savoir plus, envoie un recruteur dans sa région.',
                style: TextStyle(fontSize: 12, color: Colors.white60)),
          ),
      ];
    }
    final tuteurs = c.effectif!
        .where((t) => t.id != j.id && t.age >= 27 && (t.v(Attr.leadership) >= 12 || t.perso == Personnalite.leader || t.perso == Personnalite.professionnel))
        .toList();
    final liste7 = j.poste == Poste.gb ? c.gardiens7 : c.tireurs7;
    liste7.removeWhere((x) => !c.effectif!.any((y) => y.id == x.$1)); // partis du club
    final rang7 = liste7.indexWhere((x) => x.$1 == j.id);
    return [
      _discussion(),
      if (j.reserve) const Text('Il joue avec la réserve : il n\'est pas retenu pour les matchs de l\'équipe première.',
          style: TextStyle(color: Colors.amber)),
      if (j.age <= 23 && j.potentiel > j.note + 0.5)
        Text(
            j.reserve
                ? 'Jeune : en réserve, il ne progresse qu\'à l\'entraînement. En équipe première, chaque match le ferait progresser plus vite.'
                : 'Jeune : chaque match joué en équipe première le fait progresser plus vite${j.age <= 19 ? ' (beaucoup, à son âge)' : ''}.',
            style: const TextStyle(fontSize: 12, color: Colors.lightGreenAccent)),
      if (j.aVendre) const Text('Sur la liste des transferts : les clubs intéressés feront des offres.',
          style: TextStyle(color: Colors.amber)),
      if (j.age <= 21)
        Row(children: [
          const Text('Tuteur : '),
          Expanded(
            child: DropdownButton<int?>(
              isExpanded: true,
              value: tuteurs.any((t) => t.id == c.tuteurs[j.id]) ? c.tuteurs[j.id] : null,
              items: [
                const DropdownMenuItem(value: null, child: Text('Aucun')),
                for (final t in tuteurs)
                  DropdownMenuItem(value: t.id, child: Text('${t.complet} (${t.age} ans, ${t.infoP.nom.toLowerCase()})')),
              ],
              onChanged: (v) => setState(() {
                if (v == null) {
                  c.tuteurs.remove(j.id);
                } else {
                  c.tuteurs[j.id] = v;
                }
              }),
            ),
          ),
        ]),
      Wrap(spacing: 10, runSpacing: 8, children: [
        OutlinedButton(
          onPressed: () => setState(() => c.capitaine = j.id),
          child: Text(c.capitaine == j.id ? 'Capitaine ✔' : 'Nommer capitaine'),
        ),
        OutlinedButton(
          onPressed: () => setState(() => rang7 >= 0 ? liste7.removeAt(rang7) : liste7.add((j.id, 2))),
          child: Text('${j.poste == Poste.gb ? 'Gardien' : 'Tireur'} de 7 m${rang7 >= 0 ? ' n° ${rang7 + 1} ✔' : ''}'),
        ),
        if (j.salaire > 0)
          OutlinedButton(onPressed: _prolonger, child: const Text('Prolonger le contrat')),
        OutlinedButton(
          onPressed: () => setState(() => j.aVendre = !j.aVendre),
          child: Text(j.aVendre ? 'Retirer de la liste des transferts' : 'Mettre sur la liste des transferts'),
        ),
        OutlinedButton(
          onPressed: () => setState(() {
            j.reserve = !j.reserve;
            if (j.reserve) c.titulaires.remove(j.id);
          }),
          child: Text(j.reserve ? 'Rappeler en équipe première' : 'Envoyer en réserve'),
        ),
        if (j.age < 18)
          OutlinedButton(
            onPressed: () async {
              if (!await confirmer(context, 'Renvoyer ${j.complet} en -18 ans ?',
                  'Il quitte le groupe seniors et rejoue avec les -18 ans. Tu pourras le faire remonter plus tard.', 'Renvoyer')) {
                return;
              }
              final refus = renvoyerEnJeunes(m, j);
              if (!mounted) return;
              if (refus != null) return information(context, 'Impossible', refus);
              Navigator.pop(context);
            },
            child: const Text('Renvoyer en -18 ans'),
          ),
        if (j.age <= 23) OutlinedButton(onPressed: _preter, child: const Text('Prêter pour la saison')),
        TextButton(
          onPressed: () async {
            if (await confirmer(context, 'Libérer ${j.complet} ?', 'Il quittera le club immédiatement.', 'Libérer')) {
              liberer(m, j);
              if (mounted) Navigator.pop(context);
            }
          },
          child: const Text('Libérer', style: TextStyle(color: Colors.redAccent)),
        ),
      ]),
    ];
  }

  String? _reaction; // ce que le joueur vient de répondre

  // Parler au joueur seul à seul, une fois par semaine.
  Widget _discussion() {
    final libre = peutParler(m, j);
    Widget bouton(Discours d, IconData icone, String t) => OutlinedButton.icon(
          onPressed: libre
              ? () => setState(() => _reaction = parlerA(m, j, d))
              : null,
          icon: Icon(icone, size: 18),
          label: Text(t),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Lui parler seul à seul', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Wrap(spacing: 10, runSpacing: 6, children: [
          bouton(Discours.feliciter, Icons.thumb_up, 'Féliciter'),
          bouton(Discours.recadrer, Icons.campaign, 'Remonter les bretelles'),
        ]),
        const SizedBox(height: 4),
        Text(
            _reaction ??
                (libre
                    ? '${j.derniereNote > 0 ? 'Son dernier match : ${j.derniereNote.toStringAsFixed(1).replaceAll('.', ',')}/10. ' : ''}'
                        'Il réagit selon sa personnalité et son dernier match.'
                    : 'Tu lui as déjà parlé cette semaine.'),
            style: TextStyle(fontSize: 12, color: _reaction != null ? Colors.amber : Colors.white60)),
      ]),
    );
  }

  Future<void> _preter() async {
    final clubs = clubsPourPret(m);
    final choix = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Prêter ${j.complet} à…'),
        children: [
          for (final cl in clubs)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, cl),
              child: Text('${m.clubs[cl].nom} (niveau ${m.niveauClub(cl)})'),
            ),
        ],
      ),
    );
    if (choix == null || !mounted) return;
    preter(m, j, choix);
    Navigator.pop(context);
  }

  Future<void> _prolonger() async {
    var salaire = salaireDemande(m, j);
    var annees = 2;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text('Prolonger ${j.complet}'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Salaire proposé : ${euros(salaire)} par mois'),
            Slider(
              value: salaire.toDouble(),
              min: 0,
              max: (salaireDemande(m, j) * 2 + 100).toDouble(),
              divisions: 40,
              onChanged: (v) => set(() => salaire = v.round() ~/ 10 * 10),
            ),
            Text('Durée : ${pluriel(annees, 'saison')}'),
            Slider(value: annees.toDouble(), min: 1, max: 4, divisions: 3, onChanged: (v) => set(() => annees = v.round())),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Proposer')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final r = prolonger(m, j, salaire, annees);
    await information(context, r.accepte ? 'Accord !' : 'Refus', r.raison);
    setState(() {});
  }

  Future<void> _offre() async {
    final club = clubDe(m, j);
    final niv = m.niveauClub(m.moi);
    final plein = pleinTemps(niv);
    final (la, lo) = domicile(m, j);
    final dist = distanceKm(la, lo, m.monClub.lat, m.monClub.lon);
    var salaire = salaireDemande(m, j);
    var annees = 2;
    final loin = !plein && dist > distanceSansEmploi;
    final places = plein ? <String, int>{} : placesEmploi(m);
    // Il vient de loin : un travail lui est proposé d'office.
    var employeur = loin ? places.keys.firstOrNull : null;
    var indemnite = indemniteDemandee(m, j);
    final large = !ecranEtroit(context);
    Widget cote(List<List<Widget>> blocs) => large
        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final b in blocs) Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: b)),
          ])
        : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final b in blocs) ...b]);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          // Écran couché : fenêtre large et réglages côte à côte, pour tout voir sans défiler.
          insetPadding: large ? const EdgeInsets.symmetric(horizontal: 16, vertical: 6) : null,
          titlePadding: large ? const EdgeInsets.fromLTRB(20, 10, 20, 0) : null,
          contentPadding: large ? const EdgeInsets.fromLTRB(20, 6, 20, 0) : null,
          actionsPadding: large ? const EdgeInsets.fromLTRB(20, 0, 20, 8) : null,
          titleTextStyle: large ? Theme.of(ctx).textTheme.titleLarge : null,
          title: Text('Proposition à ${j.complet}'),
          content: SizedBox(width: large ? 640 : null, child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Il habite à ${dist.round()} km de ton club.'),
              if (club != null) Text('Son club : ${club.nom} (niveau ${m.niveauClub(club.idx)}).'),
              if (!plein) ...[
                const SizedBox(height: 8),
                Text(
                    places.isEmpty
                        ? 'Travail : tes partenaires n\'ont plus de place.${loin ? ' Il habite trop loin pour venir sans travail.' : ''}'
                        : loin
                            ? 'Travail proposé (il ne viendra pas sans) :'
                            : 'Travail proposé (facultatif, il habite près) :',
                    style: TextStyle(fontWeight: FontWeight.bold, color: loin && places.isEmpty ? Colors.orangeAccent : null)),
                Wrap(spacing: 8, children: [
                  for (final e in places.entries)
                    ChoiceChip(
                      label: Text('${nomEmployeur(e.key)}${e.value > 1 ? ' (${e.value} places)' : ''}'),
                      selected: employeur == e.key,
                      onSelected: (v) => set(() => employeur = v ? e.key : null),
                    ),
                ]),
              ],
              const SizedBox(height: 10),
              cote([
                [
                  Text('Salaire : ${salaire == 0 ? 'aucun (amateur)' : '${euros(salaire)} par mois'}'),
                  Slider(
                    value: salaire.toDouble(),
                    min: 0,
                    max: (salaireDemande(m, j) * 2 + 200).toDouble(),
                    divisions: 40,
                    onChanged: (v) => set(() => salaire = v.round() ~/ 10 * 10),
                  ),
                ],
                [
                  Text('Durée : ${pluriel(annees, 'saison')}'),
                  Slider(value: annees.toDouble(), min: 1, max: 4, divisions: 3, onChanged: (v) => set(() => annees = v.round())),
                ],
                if (club != null)
                  [
                    Text('Pour son club : ${euros(indemnite)}'),
                    Slider(
                      value: indemnite.toDouble(),
                      min: 0,
                      max: (indemniteDemandee(m, j) * 2 + 500).toDouble(),
                      divisions: 40,
                      onChanged: (v) => set(() => indemnite = v.round() ~/ 10 * 10),
                    ),
                  ],
              ]),
              const SizedBox(height: 6),
              Text('Trésorerie du club : ${euros(m.monClub.solde)}', style: const TextStyle(fontSize: 12)),
            ]),
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Envoyer')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    if (indemnite > m.monClub.solde) {
      await information(context, 'Pas assez d\'argent', 'Le club ne peut pas payer ${euros(indemnite)}.');
      return;
    }
    final p = Proposition(salaire, annees, employeur, indemnite);
    final r = evaluer(m, j, p);
    if (r.accepte) {
      if (club != null) toucher(m, club);
      signer(m, j, p);
    }
    if (!mounted) return;
    await information(context, r.accepte ? 'Accord !' : 'Refus', r.raison);
    setState(() {});
  }
}
