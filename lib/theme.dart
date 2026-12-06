// L'habillage du jeu, dans l'esprit des jeux de manager sur PC des années 2000 : panneaux bleu
// nuit aux coins carrés, bandeaux de titre, textes un peu plus petits, peu d'espace perdu.
import 'package:flutter/material.dart';

const fondJeu = Color(0xFF0B1622);
const panneauJeu = Color(0xFF14273A);
const bordJeu = Color(0xFF34506B);
const bandeauHaut = Color(0xFF2B6396), bandeauBas = Color(0xFF17395A);
const ligneA = Color(0xFF14273A), ligneB = Color(0xFF1B3249);

const degradeBandeau = BoxDecoration(
    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [bandeauHaut, bandeauBas]));

ThemeData themeJeu([TargetPlatform? platform]) {
  final forme = RoundedRectangleBorder(borderRadius: BorderRadius.circular(3));
  const marge = EdgeInsets.symmetric(horizontal: 12, vertical: 6);
  return ThemeData(
    platform: platform,
    useMaterial3: true,
    visualDensity: VisualDensity.compact,
    scaffoldBackgroundColor: fondJeu,
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2B6396), brightness: Brightness.dark)
        .copyWith(surface: fondJeu, primary: const Color(0xFFFFD54F), onPrimary: Colors.black),
    appBarTheme: const AppBarTheme(
        backgroundColor: bandeauBas,
        toolbarHeight: 44,
        titleTextStyle: TextStyle(fontFamily: 'Roboto', fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
    cardTheme: CardThemeData(
        color: panneauJeu,
        elevation: 0,
        margin: const EdgeInsets.all(3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3), side: const BorderSide(color: bordJeu))),
    dialogTheme: DialogThemeData(backgroundColor: panneauJeu, shape: forme),
    navigationBarTheme: const NavigationBarThemeData(backgroundColor: bandeauBas, height: 52),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: forme, padding: marge)),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            shape: forme, padding: marge, backgroundColor: ligneB, foregroundColor: Colors.white, side: const BorderSide(color: bordJeu))),
  );
}

// Textes légèrement réduits ; on respecte la taille choisie dans le téléphone, sans excès.
Widget echelleJeu(BuildContext context, Widget? enfant) {
  final t = MediaQuery.textScalerOf(context).scale(10) / 10;
  return MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear((t * 0.92).clamp(0.88, 1.15))),
    child: enfant!,
  );
}
