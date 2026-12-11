// Mise à jour en un clic.
//
// Le jeu lit la dernière « version publiée » du dépôt GitHub public (releases/latest).
// Chaque version porte le numéro « vN » (N = numéro de fabrication) et contient l'APK.
// Si N dépasse le numéro de la version installée, l'accueil propose « Mettre à jour » :
// l'APK est téléchargée (seulement depuis les versions publiées du dépôt, en HTTPS) puis
// l'écran « Installer » d'Android s'ouvre. Android vérifie que l'APK porte la même clé de
// signature que le jeu installé (la partie en cours est conservée) et refuse sinon.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

const _adresse = 'https://api.github.com/repos/popidici-oss/sept-de-depart/releases/latest';
// Seules adresses de téléchargement acceptées.
const _origine = 'https://github.com/popidici-oss/sept-de-depart/releases/download/';
const _canal = MethodChannel('fr.popi.sept/mise_a_jour');

// Numéro de la version installée, donné à la fabrication (--dart-define=CODE_VERSION=N).
const codeFabrication = int.fromEnvironment('CODE_VERSION');

// Empêche (ou non) la mise en veille de l'écran, sur Android.
Future<void> garderEcranAllume(bool oui) async {
  if (!Platform.isAndroid) return;
  try {
    await _canal.invokeMethod('ecranAllume', oui);
  } catch (_) {}
}

// Ouvre le menu « Partager » d'Android pour un fichier du dossier temporaire « partage ».
Future<void> partagerFichier(File f) => _canal.invokeMethod('partager', {'chemin': f.path});

class VersionDisponible {
  final int code;
  final String nom, notes, adresse;
  final int taille;
  VersionDisponible(this.code, this.nom, this.notes, this.adresse, this.taille);
}

Future<int> codeInstalle() async {
  if (Platform.isAndroid) {
    try {
      return (await _canal.invokeMethod<int>('versionInstallee')) ?? codeFabrication;
    } catch (_) {
      return codeFabrication;
    }
  }
  return codeFabrication;
}

Future<VersionDisponible?> chercherMiseAJour() async {
  if (!Platform.isAndroid) return null;
  try {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    final req = await client.getUrl(Uri.parse(_adresse));
    req.headers.set('User-Agent', 'sept-de-depart');
    req.headers.set('Accept', 'application/vnd.github+json');
    final rep = await req.close().timeout(const Duration(seconds: 10));
    if (rep.statusCode != 200) return null;
    final j = jsonDecode(await rep.transform(utf8.decoder).join());
    final tag = (j['tag_name'] ?? '') as String;
    final code = int.tryParse(tag.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    if (code <= await codeInstalle()) return null;
    for (final a in j['assets'] as List) {
      final nom = a['name'] as String;
      final url = a['browser_download_url'] as String? ?? '';
      if (nom.endsWith('.apk') && url.startsWith(_origine)) {
        return VersionDisponible(code, j['name'] ?? tag, j['body'] ?? '', a['browser_download_url'], a['size'] ?? 0);
      }
    }
  } catch (_) {}
  return null;
}

// Télécharge puis installe. [progres] reçoit une valeur entre 0 et 1.
Future<String> installer(VersionDisponible v, void Function(double) progres) async {
  if (!Platform.isAndroid || !v.adresse.startsWith(_origine)) return 'Mise à jour impossible depuis cette adresse.';
  final dossier = Directory('${(await getTemporaryDirectory()).path}/mises_a_jour');
  await dossier.create(recursive: true);
  final f = File('${dossier.path}/sept-de-depart.apk');
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await client.getUrl(Uri.parse(v.adresse));
    req.headers.set('User-Agent', 'sept-de-depart');
    final rep = await req.close().timeout(const Duration(seconds: 30));
    if (rep.statusCode != 200) return 'Téléchargement impossible (${rep.statusCode}).';
    final sortie = f.openWrite();
    var recu = 0;
    try {
      // Plus d'une minute sans rien recevoir : on abandonne.
      await for (final bloc in rep.timeout(const Duration(seconds: 60))) {
        sortie.add(bloc);
        recu += bloc.length;
        if (v.taille > 0) progres(recu / v.taille);
      }
    } finally {
      await sortie.close();
    }
  } catch (_) {
    return 'Téléchargement interrompu : vérifie la connexion et réessaie.';
  } finally {
    client.close();
  }
  if (v.taille > 0 && await f.length() != v.taille) return 'Le fichier téléchargé est incomplet.';
  final r = await _canal.invokeMethod<String>('installer', {'chemin': f.path});
  return r == 'autorisation'
      ? 'Autorise le jeu à installer des applications, puis appuie de nouveau sur « Mettre à jour ».'
      : 'Confirme l\'installation sur l\'écran d\'Android.';
}
