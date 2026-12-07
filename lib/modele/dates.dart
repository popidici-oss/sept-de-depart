// Les vraies dates de la saison. La trêve de Noël sert de repère : la dernière journée avant elle
// se joue le dernier samedi jusqu'au 20 décembre, les autres s'en déduisent.
// Les petits championnats (14 journées ou moins) jouent un week-end sur deux.
import 'calendrier.dart';
import 'monde.dart';

const _jours = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
const _mois = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
];
const _moisCourts = ['janv.', 'févr.', 'mars', 'avril', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];

String _jour(DateTime d) => d.day == 1 ? '1er' : '${d.day}';
String dateLongue(DateTime d) => '${_jours[d.weekday - 1]} ${_jour(d)} ${_mois[d.month - 1]}';
String dateCourte(DateTime d) => '${_jours[d.weekday - 1].substring(0, 3)}. ${_jour(d)} ${_moisCourts[d.month - 1]}';
String dateAnnee(DateTime d) => '${dateCourte(d)} ${d.year}';

DateTime _samediAvant(int annee, int mois, int jour) {
  final d = DateTime.utc(annee, mois, jour);
  return d.subtract(Duration(days: (d.weekday - DateTime.saturday) % 7));
}

// Le samedi de la journée [s].
DateTime dateSemaine(Monde m, int s) {
  final n = m.place.containsKey(m.monEquipe) ? m.pouleDe(m.monEquipe).journees.length : 0;
  final noel = n ~/ 2;
  if (noel < 1) return _samediAvant(m.saison, 9, 12).add(Duration(days: 7 * (s - 1)));
  final treves = {for (final t in trevesDe(m)) t.apres: t.semaines};
  int ecart(int k) => treves.containsKey(k) ? treves[k]! + 1 : n <= 14 && k > 0 ? 2 : 1;
  var d = _samediAvant(m.saison, 12, 20);
  if (s <= noel) {
    for (var k = s; k < noel; k++) {
      d = d.subtract(Duration(days: 7 * ecart(k)));
    }
    return d;
  }
  for (var k = noel; k < s && k < n; k++) {
    d = d.add(Duration(days: 7 * ecart(k)));
  }
  if (s > n) {
    // Mon championnat est fini, d'autres continuent : on ne dépasse pas la fin juin.
    final reste = _samediAvant(m.saison + 1, 6, 26).difference(d).inDays ~/ 7, total = m.nbJournees - n;
    d = d.add(Duration(days: 7 * (total <= reste ? s - n : reste <= 0 ? 0 : (s - n) * reste ~/ total)));
  }
  return d;
}

// Les coupes se jouent en semaine, après la journée de championnat.
DateTime dateCoupe(Monde m, int s, Competition c) =>
    dateSemaine(m, s).add(Duration(days: c == Competition.championnat ? 0 : c == Competition.coupe ? 4 : 5));

DateTime _reprise(Monde m) => dateSemaine(m, 1).subtract(Duration(days: 7 * m.prepa));

// Le prochain rendez-vous : c'est la date affichée en haut de l'écran.
DateTime dateActuelle(Monde m) {
  if (m.prepa > 0) return _reprise(m);
  if (m.coupesEnAttente) return dateSemaine(m, m.semaine).add(const Duration(days: 4));
  if (m.treve > 0) return dateSemaine(m, m.semaine).add(const Duration(days: 7));
  return dateSemaine(m, m.saisonFinie ? m.semaine : m.semaine + 1);
}

// La date d'un événement qui vient d'arriver (messages).
DateTime dateEvenement(Monde m) => m.semaine == 0 ? _reprise(m) : dateSemaine(m, m.semaine);
