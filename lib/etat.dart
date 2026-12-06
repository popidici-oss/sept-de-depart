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
  static int emplacement = 1; // 1, 2 ou 3
  static final r = Random();

  static Future<Map<String, dynamic>> fixe() async =>
      _fixe ??= jsonDecode(await rootBundle.loadString('assets/monde.json'));

  static Future<File> fichier([int? n]) async {
    final e = n ?? emplacement;
    final essai = Platform.environment['SEPT_SAUVEGARDE'];
    if (essai != null) return File(e == 1 ? essai : '$essai.$e');
    final dir = await getApplicationSupportDirectory();
    return File(e == 1 ? '${dir.path}/partie.sav' : '${dir.path}/partie-$e.sav');
  }

  static Future<void> sauver() async {
    if (monde != null) await sv.enregistrer(monde!, await fichier());
  }

  static Future<Monde?> charger([int? n]) async => sv.charger(await fixe(), await fichier(n));

  static Future<void> effacer() async {
    final f = await fichier();
    if (await f.exists()) await f.delete();
    monde = null;
  }
}
