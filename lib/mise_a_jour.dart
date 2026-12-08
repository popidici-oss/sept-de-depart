// Mise à jour en un clic.
//
// Le jeu lit la dernière « version publiée » du dépôt GitHub public (releases/latest).
// Chaque version porte le numéro « vN » (N = numéro de fabrication) et contient l'APK et
// l'archive Linux. Si N dépasse le numéro de la version installée, l'accueil propose
// « Mettre à jour » :
//  - Android : l'APK est téléchargée puis l'écran « Installer » s'ouvre (même clé de
//    signature : la partie en cours est conservée) ;
//  - Linux : l'archive est téléchargée, décompressée par-dessus le jeu, puis le jeu redémarre.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

const _adresse = 'https://api.github.com/repos/popidici-oss/sept-de-depart/releases/latest';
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
  if (!Platform.isAndroid && !Platform.isLinux) return null;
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
    final voulu = Platform.isAndroid ? '.apk' : 'linux.tar.gz';
    for (final a in j['assets'] as List) {
      final nom = a['name'] as String;
      if (nom.endsWith(voulu)) {
        return VersionDisponible(code, j['name'] ?? tag, j['body'] ?? '', a['browser_download_url'], a['size'] ?? 0);
      }
    }
  } catch (_) {}
  return null;
}

// Télécharge puis installe. [progres] reçoit une valeur entre 0 et 1.
Future<String> installer(VersionDisponible v, void Function(double) progres) async {
  final dossier = Directory('${(await getTemporaryDirectory()).path}/mises_a_jour');
  await dossier.create(recursive: true);
  final f = File('${dossier.path}/${Platform.isAndroid ? 'sept-de-depart.apk' : 'sept-de-depart-linux.tar.gz'}');
  final client = HttpClient();
  final req = await client.getUrl(Uri.parse(v.adresse));
  req.headers.set('User-Agent', 'sept-de-depart');
  final rep = await req.close();
  if (rep.statusCode != 200) return 'Téléchargement impossible (${rep.statusCode}).';
  final sortie = f.openWrite();
  var recu = 0;
  await for (final bloc in rep) {
    sortie.add(bloc);
    recu += bloc.length;
    if (v.taille > 0) progres(recu / v.taille);
  }
  await sortie.close();
  if (v.taille > 0 && await f.length() != v.taille) return 'Le fichier téléchargé est incomplet.';
  if (Platform.isAndroid) {
    final r = await _canal.invokeMethod<String>('installer', {'chemin': f.path});
    return r == 'autorisation'
        ? 'Autorise le jeu à installer des applications, puis appuie de nouveau sur « Mettre à jour ».'
        : 'Confirme l\'installation sur l\'écran d\'Android.';
  }
  // Linux : le jeu est dans …/bundle/ ; l'archive contient « bundle/ ».
  final bundle = File(Platform.resolvedExecutable).parent;
  final res = await Process.run('tar', ['xzf', f.path, '-C', bundle.parent.path]);
  if (res.exitCode != 0) return 'Décompression impossible : ${res.stderr}';
  await Process.start(Platform.resolvedExecutable, [], mode: ProcessStartMode.detached);
  exit(0);
}
