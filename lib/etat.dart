// L'état du jeu partagé par tous les écrans : la partie en cours et sa sauvegarde.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'modele/monde.dart';
import 'modele/sauvegarde.dart' as sv;

class Jeu {
  static Map<String, dynamic>? _fixe;
  static Monde? monde;
  static int emplacement = 1; // 1, 2 ou 3
  static final r = Random();
  static final change = ValueNotifier(0); // une fiche a pu modifier la partie : le bureau se redessine

  static Future<Map<String, dynamic>> fixe() async =>
      _fixe ??= jsonDecode(await rootBundle.loadString('assets/monde.json'));

  static Future<File> fichier([int? n]) async {
    final e = n ?? emplacement;
    final essai = Platform.environment['SEPT_SAUVEGARDE'];
    if (essai != null) return File(e == 1 ? essai : '$essai.$e');
    final dir = await getApplicationSupportDirectory();
    return File(e == 1 ? '${dir.path}/partie.sav' : '${dir.path}/partie-$e.sav');
  }

  // Les sauvegardes passent l'une après l'autre : deux écritures en même temps se gêneraient.
  static Future<void> _derniere = Future.value();
  static Future<void> sauver() {
    final m = monde, e = emplacement;
    if (m == null) return Future.value();
    return _derniere = _derniere.catchError((_) {}).then((_) async => sv.enregistrer(m, await fichier(e)));
  }

  static Future<Monde?> charger([int? n]) async => sv.charger(await fixe(), await fichier(n));

  // Une copie de la partie, à envoyer au PC : l'original n'est jamais touché.
  static Future<File> copiePourPartage(int n) async {
    await _derniere.catchError((_) {});
    final dossier = Directory('${(await getTemporaryDirectory()).path}/partage');
    await dossier.create(recursive: true);
    return (await fichier(n)).copy('${dossier.path}/sept-de-depart-partie-$n.sav');
  }

  static Future<void> effacer() async {
    await _derniere.catchError((_) {});
    final f = await fichier();
    if (await f.exists()) await f.delete();
    monde = null;
  }
}
