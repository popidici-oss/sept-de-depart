// Sauvegarde compressée de la partie. Les données fixes (noms, positions des clubs) viennent
// de assets/monde.json ; on ne sauvegarde que ce qui change.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'joueur.dart';
import 'club.dart';
import 'monde.dart';
import 'extras.dart';
import 'amateurs.dart';
import 'cellule.dart';
import 'jeunes.dart';
import 'supporters.dart';
import 'europe.dart';
import 'retours.dart';
import 'departs.dart';
import 'memoire.dart';

Map<String, dynamic> versJson(Monde m) => {
      'v': 1,
      'moi': m.moi,
      'graine': m.graine,
      'saison': m.saison,
      'semaine': m.semaine,
      'confiance': m.confiance,
      'objectif': m.objectif,
      'limoge': m.limoge,
      'pid': prochainIdJoueur,
      'clubs': [for (final c in m.clubs) c.versJson()],
      'forces': [for (final e in m.equipes) double.parse(e.force.toStringAsFixed(2))],
      'divisions': [
        for (final d in m.divisions)
          [
            for (final p in d.poules)
              {
                'e': p.equipes,
                'j': [for (final j in p.journees) [for (final r in j) r.versJson()]],
              }
          ]
      ],
      'libres': [for (final j in m.libres) j.versJson()],
      'staff': [for (final s in m.staffLibre) s.versJson()],
      'msg': [for (final x in m.messages) x.versJson()],
      'offres': [for (final o in m.offres) o.versJson()],
      'coupe': m.coupe?.versJson(),
      'histo': m.historique,
      'repc': m.reputationCoach, 'ami': m.amicaux, 'ral': m.rallongeDemandee, 'prepa': m.prepa, 'acs': m.amicalCetteSemaine, 'edi': m.modeEdition,
      'ret': true, 'eq22': true, 'eq23': true, 'trv': m.treve, 'stg': m.stageFait, 'cea': m.coupesEnAttente,
      'dep': [for (final d in m.departs) d.versJson()], 'tdp': m.toursDeparts,
      'prets': [for (final p in m.prets) [p.$1, p.$2]], 'actu': m.actualites, 'oe': m.offresEmploi,
      'suivis': m.suivis.toList(),
      'annonces': [for (final a in m.annonces) a.versJson()],
      'jeunes': [for (final j in m.jeunesProposes) j.versJson()],
      'sup': m.supporters.versJson(),
      'conf': [for (final k in m.conflits) k.versJson()],
      'eur': [for (final c in m.europe) c.versJson()],
      'cel': m.cellule.versJson(), 'j18': [for (final j in m.jeunes18) j.versJson()], 'mj': m.monteesJeunes, 'rj': m.recruesJeunes, 'jp': m.jeunesPartis.toList(),
      'pep': m.pepites.toList(), 'prg': m.proteges.toList(), 'sol': [for (final x in m.sollicitations) x.versJson()],
    };

Monde depuisJson(Map<String, dynamic> fixe, Map<String, dynamic> s) {
  // Une sauvegarde faite avec une autre version de la pyramide ne peut pas être relue.
  if ((s['clubs'] as List).length != (fixe['clubs'] as List).length ||
      (s['forces'] as List).length != (fixe['equipes'] as List).length) {
    throw const FormatException('pyramide différente');
  }
  final nomsLigues = [for (final l in fixe['ligues']) l[0] as String];
  final nomsComites = [for (final c in fixe['comites']) c[0] as String];
  final clubs = <Club>[];
  for (var i = 0; i < (fixe['clubs'] as List).length; i++) {
    final c = fixe['clubs'][i];
    final club = Club(i, c[0], c[1], c[2], c[3], (c[4] as num).toDouble(),
        (c[5] as num).toDouble(), 0, 0);
    if ((c as List).length > 6) {
      club.pays = c[6];
      club.bonusForce = (c[7] as num).toDouble();
    }
    clubs.add(club);
  }
  // La graine de chaque club est retrouvée comme à la création.
  final equipes = <EquipeJeu>[
    for (var i = 0; i < (fixe['equipes'] as List).length; i++)
      EquipeJeu(fixe['equipes'][i][0], fixe['equipes'][i][1], (s['forces'][i] as num).toDouble()),
  ];
  final divisions = <Division>[];
  for (var d = 0; d < (fixe['divisions'] as List).length; d++) {
    final x = fixe['divisions'][d];
    final poules = <Poule>[];
    final sp = s['divisions'][d] as List;
    for (var p = 0; p < sp.length; p++) {
      final nom = p < (x['poules'] as List).length ? x['poules'][p]['nom'] as String : 'Poule ${p + 1}';
      final pl = Poule(nom, List<int>.from(sp[p]['e']));
      pl.journees = [
        for (final j in sp[p]['j']) [for (final r in j) Rencontre(r[0], r[1], r[2], r[3])]
      ];
      poules.add(pl);
    }
    divisions.add(Division(x['niveau'], x['nom'], x['ligue'], x['comite'], poules)..pays = x['pays'] ?? 'FRA');
  }
  final m = Monde(nomsLigues, nomsComites, _avecGraines(clubs, s), equipes, divisions, s['moi'],
      s['graine'], s['saison']);
  m.semaine = s['semaine'];
  m.confiance = s['confiance'];
  m.objectif = s['objectif'] ?? '';
  m.limoge = s['limoge'] ?? false;
  prochainIdJoueur = s['pid'];
  for (var i = 0; i < m.clubs.length; i++) {
    m.clubs[i].chargerJson(s['clubs'][i]);
  }
  m.libres.addAll([for (final j in s['libres']) Joueur.depuisJson(j)]);
  m.staffLibre.addAll([for (final x in s['staff']) Membre.depuisJson(x)]);
  m.messages.addAll([for (final x in s['msg']) Message(x[0], x[1], x[2], x[3], x[4], x.length > 5 ? x[5] : null)]);
  m.offres.addAll([for (final o in s['offres'] ?? []) Offre(o[0], o[1], o[2])]);
  if (s['coupe'] != null) m.coupe = Coupe.depuisJson(s['coupe']);
  m.historique.addAll(List<String>.from(s['histo'] ?? []));
  m.reputationCoach = s['repc'] ?? 20;
  m.amicaux = s['ami'] ?? 0;
  m.prepa = s['prepa'] ?? 0;
  m.amicalCetteSemaine = s['acs'] ?? false;
  m.modeEdition = s['edi'] ?? false;
  m.treve = s['trv'] ?? 0;
  m.stageFait = s['stg'] ?? false;
  m.coupesEnAttente = s['cea'] ?? false;
  m.departs.addAll([for (final d in s['dep'] ?? []) Depart.depuisJson(d)]);
  m.toursDeparts = s['tdp'] ?? 0;
  if (s['tdp'] == null) amorcerMemoire(m); // partie d'avant la version 20
  m.rallongeDemandee = s['ral'] ?? false;
  m.prets.addAll([for (final p in s['prets'] ?? []) (p[0] as int, p[1] as int)]);
  m.actualites.addAll(List<String>.from(s['actu'] ?? []));
  m.offresEmploi.addAll(List<int>.from(s['oe'] ?? []));
  m.suivis.addAll(List<int>.from(s['suivis'] ?? []));
  m.annonces.addAll([for (final a in s['annonces'] ?? []) PetiteAnnonce.depuisJson(a)]);
  m.jeunesProposes.addAll([for (final j in s['jeunes'] ?? []) Joueur.depuisJson(j)]);
  m.supporters = Supporters.depuisJson(s['sup']);
  m.conflits.addAll([for (final k in s['conf'] ?? []) Conflit(k[0], k[1], k[2], k[3])]);
  m.europe.addAll([for (final c in s['eur'] ?? []) CoupeEurope.depuisJson(c)]);
  if (s['cel'] != null) {
    m.cellule.charger(s['cel']);
  } else {
    for (final id in m.suivis) {
      m.cellule.connus[id] = 0; // déjà observés avant la version 22
    }
  }
  m.jeunes18.addAll([for (final j in s['j18'] ?? []) Joueur.depuisJson(j)]);
  m.monteesJeunes = s['mj'] ?? 0;
  m.recruesJeunes = s['rj'] ?? 0;
  m.jeunesPartis.addAll(List<int>.from(s['jp'] ?? []));
  m.pepites.addAll(List<int>.from(s['pep'] ?? []));
  m.proteges.addAll(List<int>.from(s['prg'] ?? []));
  m.sollicitations.addAll([for (final x in s['sol'] ?? []) Sollicitation.depuisJson(x)]);
  amorcerCellule(m);
  if (s['j18'] == null) completerJeunes(m);
  if (s['eq22'] == null) {
    // Partie d'avant la version 22 : les clubs pros montent au nouveau niveau. Mes joueurs ne changent pas.
    for (var e = 0; e < m.equipes.length; e++) {
      final niv = m.niveauDe(e), q = m.equipes[e];
      if (niv > 2 || q.club == m.moi) continue;
      q.force += niv == 1 ? 1.4 : 0.4;
      for (final j in m.clubs[q.club].effectif ?? <Joueur>[]) {
        releverJoueur(j, min(19.5, j.note + (niv == 1 ? 1.0 : 0.3)));
        releverJoueur(j, q.force - 0.8);
      }
    }
  }
  if (s['eq22'] == null) {
    for (final j in m.monClub.effectif ?? <Joueur>[]) {
      if (j.carriereMatchs >= 20) j.saisonsCoach = max(j.saisonsCoach, 1);
    }
    m.message('Les nouveautés de la version 22',
        'Tes joueurs gardent exactement leurs qualités. Les étoiles en or sont plus dures à obtenir : certains en affichent un peu moins, sans être moins forts.\n'
        'La Division 1 est bien plus forte et les progrès sont plus lents.\n'
        'Pour découvrir des joueurs, envoie ton recruteur (onglet Recrutement).\n'
        'Tes -18 ans : onglet Effectif, bouton « -18 ».\n'
        'Combinaisons et exclusions : onglet Tactique.');
  }
  if (s['eq23'] == null) {
    m.message('Les nouveautés de la version 23',
        'Onglet Tactique : deux demi-terrains. En attaque, touche un poste pour choisir qui y joue ; en défense, touche une place '
        'pour choisir qui y défend, ou fais entrer un défenseur du banc à la place d\'un attaquant (il se fatigue bien moins).\n'
        'Tes choix comptent vraiment : système de défense adapté à tes joueurs, bonnes places, forme, fatigue, préparation.\n'
        'Après chaque match, le rapport du staff explique ce qui a marché et ce qu\'il faut changer.\n'
        'Entraînement : les séances de maîtrise deviennent des séances de préparation (mise en place défensive, répétition des '
        'combinaisons, supériorité et infériorité numériques) : leur effet dure tant qu\'elles sont au programme.\n'
        'Nouvelle qualité « Jeu avec le pivot ». Nouvelles combinaisons : l\'espagnole et le yago (la kempa disparaît).\n'
        'Un arrière peut jouer à un autre poste de la base arrière sans travail. Un jeune qui joue en équipe première progresse plus vite.\n'
        'Effectif : bouton « Réserve ». Un moins de 18 ans peut être renvoyé en -18 ans depuis sa fiche.\n'
        'Mode édition : à activer dans l\'onglet Club. Les crayons (joueurs, nom des clubs) n\'apparaissent qu\'en mode édition.');
  }
  if (s['ret'] == null) {
    // Partie d'avant la version 19. Quoi qu'il arrive, la partie doit s'ouvrir.
    try {
      retrouverJoueurs(m);
    } catch (_) {}
  }
  return m;
}

List<Club> _avecGraines(List<Club> clubs, Map<String, dynamic> s) {
  final graines = s['graines'] as List?;
  if (graines == null) return clubs;
  return [
    for (var i = 0; i < clubs.length; i++)
      Club(i, clubs[i].nom, clubs[i].ville, clubs[i].ligue, clubs[i].comite, clubs[i].lat,
          clubs[i].lon, graines[i], 0)
        ..pays = clubs[i].pays
        ..bonusForce = clubs[i].bonusForce
  ];
}

Map<String, dynamic> versJsonComplet(Monde m) =>
    versJson(m)..['graines'] = [for (final c in m.clubs) c.graine];

Future<void> enregistrer(Monde m, File f) async {
  await f.parent.create(recursive: true);
  final tmp = File('${f.path}.tmp');
  final octets = GZipCodec(level: 6).encode(utf8.encode(jsonEncode(versJsonComplet(m))));
  await tmp.writeAsBytes(octets, flush: true);
  await tmp.rename(f.path);
}

Future<Monde?> charger(Map<String, dynamic> fixe, File f) async {
  try {
    if (!await f.exists()) return null;
    final s = jsonDecode(utf8.decode(GZipCodec().decode(await f.readAsBytes())));
    return depuisJson(fixe, s);
  } catch (e) {
    return null;
  }
}
