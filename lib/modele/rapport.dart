// Le rapport du staff après un match : ce qui a marché, ce qui a coincé, et un conseil.
// Tout vient de ce qui s'est passé dans le match (les actions, les statistiques, la fatigue).
import '../moteur.dart';

class LigneRapport {
  final String texte;
  final bool conseil;
  const LigneRapport(this.texte, {this.conseil = false});
}

const _nomZone = {'loin': 'de loin', 'pivot': 'au pivot et près des 6 m', 'aile': 'à l\'aile', 'ca': 'en contre-attaque', 'sept': 'sur jet de 7 m'};

List<LigneRapport> rapportDuStaff(Match x, Camp moi) {
  final ia = identical(moi, x.a) ? 0 : 1;
  final adv = x.eq(1 - ia);
  final l = <LigneRapport>[];
  final miens = x.possessions.where((p) => p.att == ia && p.tireur != null).toList();
  final siens = x.possessions.where((p) => p.att == 1 - ia && p.tireur != null).toList();

  // Buts et tirs par zone.
  Map<String, (int, int)> parZone(List<Possession> l) {
    final r = <String, (int, int)>{};
    for (final p in l) {
      if (p.issue == Issue.perte) continue;
      final (b, t) = r[p.zone] ?? (0, 0);
      r[p.zone] = (b + (p.but ? 1 : 0), t + 1);
    }
    return r;
  }

  String detail(Map<String, (int, int)> z) => [
        for (final k in ['loin', 'pivot', 'aile', 'ca', 'sept'])
          if (z[k] != null) '${z[k]!.$1}/${z[k]!.$2} ${_nomZone[k]}'
      ].join(', ');
  final zm = parZone(miens), za = parZone(siens);
  l.add(LigneRapport('Attaque : ${detail(zm)}.'));
  l.add(LigneRapport('Défense : buts encaissés ${detail(za)}.'));

  // Où la défense a souffert : la zone qui a le plus encaissé en attaque placée, et qui la gardait.
  final placees = {for (final k in ['loin', 'pivot', 'aile']) k: za[k] ?? (0, 0)};
  final pire = placees.entries.reduce((u, v) => u.value.$1 >= v.value.$1 ? u : v);
  if (pire.value.$1 >= 6 && pire.value.$1 >= pire.value.$2 * 0.55) {
    final defs = moi.defenseursDeChamp(const {});
    final pl = moi.placesDefenseurs(defs);
    final gardiens = [for (final e in pl.entries) if (zonePlace[e.value] == pire.key) e.key];
    final sys = moi.tactique.defense;
    l.add(LigneRapport('La défense a souffert ${_nomZone[pire.key]} : ${pire.value.$1} buts sur ${pire.value.$2} tirs'
        '${gardiens.isEmpty ? '' : ' (${gardiens.map((j) => '${j.court} en ${nomPlace(pl[j]!, sys).toLowerCase()}').join(', ')})'}.'));
    l.add(LigneRapport(
        switch (pire.key) {
          'loin' => sys == Systeme.d60
              ? 'Conseil : leurs arrières tirent librement face à ta 6-0. Une 5-1, une 3-2-1 ou une 4-2 monte sur eux.'
              : 'Conseil : mets aux places de demis des joueurs costauds, bons en duel et au contre.',
          'pivot' => sys == Systeme.d60
              ? 'Conseil : renforce le centre de ta défense avec des joueurs grands, forts et bons au contre.'
              : 'Conseil : ta défense avancée ouvre le pivot. Une 6-0 le ferme mieux, ou place au centre tes joueurs les plus forts.',
          _ => 'Conseil : aux places d\'extérieurs, il faut de la vitesse et des interceptions.',
        },
        conseil: true));
  }

  // Ballons récupérés.
  final s = x.stats;
  final recup = [
    for (final j in moi.feuille)
      if (s[j]!.interceptions + s[j]!.contres > 0) (j, s[j]!.interceptions, s[j]!.contres)
  ]..sort((u, v) => (v.$2 + v.$3).compareTo(u.$2 + u.$3));
  if (recup.isNotEmpty) {
    l.add(LigneRapport('Ballons gagnés : ${recup.take(3).map((r) => '${r.$1.court} ${r.$2 > 0 ? '${r.$2} interception${r.$2 > 1 ? 's' : ''}' : ''}'
        '${r.$2 > 0 && r.$3 > 0 ? ', ' : ''}${r.$3 > 0 ? '${r.$3} contre${r.$3 > 1 ? 's' : ''}' : ''}').join(' ; ')}.'));
  }
  final pertes = x.possessions.where((p) => p.att == ia && p.issue == Issue.perte).length;
  if (pertes >= 8) {
    l.add(LigneRapport('$pertes ballons perdus${moi.tactique.rythme == Rythme.rapide ? ' : le rythme rapide en coûte' : ''}.'));
    if (pertes >= 12) {
      l.add(const LigneRapport('Conseil : trop de ballons perdus. Un rythme plus lent et des séances « Technique et passes » aideraient.', conseil: true));
    }
  }

  // Gardiens.
  int arr(Camp c) => c.feuille.where((j) => j.poste == Poste.gb).fold(0, (t, j) => t + s[j]!.arrets);
  int cad(Camp c) => c.feuille.where((j) => j.poste == Poste.gb).fold(0, (t, j) => t + s[j]!.tirsCadresSubis);
  String pc(Camp c) => cad(c) == 0 ? '—' : '${(arr(c) * 100 / cad(c)).round()} %';
  l.add(LigneRapport('Gardiens : ${pc(moi)} d\'arrêts pour nous, ${pc(adv)} pour eux.'));

  // Combinaisons.
  final combos = x.possessions.where((p) => p.att == ia && p.combinaison != Combinaison.libre && p.type == TypeAttaque.placee).toList();
  if (combos.length >= 4) {
    final ok = combos.where((p) => p.texte.contains('bien joué')).length;
    final lues = combos.where((p) => p.texte.contains(' a lu ')).length;
    l.add(LigneRapport('Combinaisons : $ok réussies, $lues lues par la défense, sur ${combos.length}.'));
    if (lues > ok && lues >= 4) {
      l.add(const LigneRapport('Conseil : la défense lit tes combinaisons. Varie-les, ou ajoute une séance « Répétition des combinaisons ».', conseil: true));
    }
  }

  // Fatigue en fin de match.
  final epuises = [
    for (final j in moi.terrain.values)
      if (j.poste != Poste.gb && (moi.fatigue[j] ?? 0) >= 55) j
  ];
  if (epuises.isNotEmpty) {
    l.add(LigneRapport('Épuisé${epuises.length > 1 ? 's' : ''} en fin de match : ${epuises.map((j) => j.court).join(', ')}.'));
    l.add(const LigneRapport('Conseil : partage le temps de jeu (onglet Tactique), ou fais défendre un spécialiste à leur place : '
        'un joueur qui ne fait qu\'attaquer ou que défendre se fatigue beaucoup moins.', conseil: true));
  }

  // Les spécialistes défensifs.
  final specialistes = moi.enDefense.values.where((j) => s[j]!.minutes > 5).toList();
  for (final j in specialistes) {
    l.add(LigneRapport('${j.court} a défendu ${s[j]!.minutes.round()} minutes : ${s[j]!.interceptions} interception${s[j]!.interceptions > 1 ? 's' : ''}, '
        '${s[j]!.contres} contre${s[j]!.contres > 1 ? 's' : ''}${s[j]!.exclusions > 0 ? ', ${s[j]!.exclusions} exclusion${s[j]!.exclusions > 1 ? 's' : ''}' : ''}.'));
  }
  return l;
}

String texteRapport(Match x, Camp moi) => rapportDuStaff(x, moi).map((r) => r.texte).join('\n');
