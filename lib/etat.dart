// L'état du jeu partagé par tous les écrans : la partie en cours et sa sauvegarde.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'modele/monde.dart';
import 'modele/sauvegarde.dart' as sv;

class Jeu {
  static Map<String, dynamic>? _fixe;
  static Monde? monde;
  static final r = Random();

  static Future<Map<String, dynamic>> fixe() async =>
      _fixe ??= jsonDecode(await rootBundle.loadString('assets/monde.json'));

  static Future<File> fichier() async {
    final essai = Platform.environment['SEPT_SAUVEGARDE'];
    if (essai != null) return File(essai);
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/partie.sav');
  }

  static Future<void> sauver() async {
    if (monde != null) await sv.enregistrer(monde!, await fichier());
  }

  static Future<Monde?> charger() async => sv.charger(await fixe(), await fichier());

  static Future<void> effacer() async {
    final f = await fichier();
    if (await f.exists()) await f.delete();
    monde = null;
  }
}
