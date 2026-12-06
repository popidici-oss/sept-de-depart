// Sens de l'écran sur téléphone : couché par défaut, debout ou automatique. Le choix est retenu.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

enum SensEcran {
  auto('Automatique (réglage du téléphone)', Icons.screen_rotation, []),
  couche('Écran couché', Icons.stay_current_landscape,
      [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]),
  debout('Écran debout', Icons.stay_current_portrait, [DeviceOrientation.portraitUp]);

  final String nom;
  final IconData icone;
  final List<DeviceOrientation> sens;
  const SensEcran(this.nom, this.icone, this.sens);
}

SensEcran sensEcran = SensEcran.couche;

Future<File> _fichier() async => File('${(await getApplicationSupportDirectory()).path}/ecran.txt');

Future<void> chargerSensEcran() async {
  if (!Platform.isAndroid) return;
  try {
    final nom = (await (await _fichier()).readAsString()).trim();
    sensEcran = SensEcran.values.firstWhere((s) => s.name == nom, orElse: () => SensEcran.couche);
  } catch (_) {} // premier lancement : pas encore de choix
  await SystemChrome.setPreferredOrientations(sensEcran.sens);
}

Future<void> choisirSensEcran(SensEcran s) async {
  sensEcran = s;
  await SystemChrome.setPreferredOrientations(s.sens);
  try {
    await (await _fichier()).writeAsString(s.name);
  } catch (_) {}
}

// Le bouton de rotation (téléphone seulement).
class BoutonRotation extends StatelessWidget {
  const BoutonRotation({super.key});
  @override
  Widget build(BuildContext context) => Theme.of(context).platform != TargetPlatform.android
      ? const SizedBox.shrink()
      : PopupMenuButton<SensEcran>(
          tooltip: 'Tourner l\'écran',
          icon: const Icon(Icons.screen_rotation),
          onSelected: choisirSensEcran,
          itemBuilder: (_) => [
            for (final s in SensEcran.values)
              PopupMenuItem(
                value: s,
                child: Row(children: [
                  Icon(s.icone, color: s == sensEcran ? Colors.amber : null),
                  const SizedBox(width: 12),
                  Flexible(child: Text(s.nom)),
                ]),
              ),
          ],
        );
}
