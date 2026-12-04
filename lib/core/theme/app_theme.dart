import 'package:material_ui/material_ui.dart';

import 'app_spacing.dart';

/// (Enrico) aussehen der ganzen app: farben, ecken, knöpfe, eingabefelder.
/// - alles an einer stelle -> die app wirkt einheitlich, und eine änderung
///   (z. b. eine andere grundfarbe) wirkt sofort überall
/// - es gibt eine helle und eine dunkle variante; welche gilt, entscheidet
///   die einstellung des handys
///
/// technisch:
/// - material 3 = aktuelle design-sprache von google, in flutter eingebaut
/// - alle farben entstehen aus einer einzigen grundfarbe
///   ([ColorScheme.fromSeed]): flutter berechnet daraus passende töne für
///   hintergrund, knöpfe, hinweise usw., in hell und dunkel
/// - widgets holen farben nur über `Theme.of(context).colorScheme`
///   -> feste farben außerhalb dieser datei sind nicht erlaubt, sonst
///      passen sie im dunkelmodus nicht
abstract final class AppTheme {
  /// grundfarbe der app (brettspiel-grün), daraus entstehen alle anderen
  static const Color _seed = Color(0xFF2E7D5B);

  /// helle variante
  static ThemeData light() => _build(Brightness.light);

  /// dunkle variante
  static ThemeData dark() => _build(Brightness.dark);

  /// baut das theme; hell und dunkel unterscheiden sich nur in [brightness]
  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    );
    // gleiche abrundung für karten, felder und knöpfe -> wirkt aus einem guss
    final radius = BorderRadius.circular(AppSpacing.md);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      // eine hintergrundfarbe für alle screens
      // (`surface`; das ältere `background` ist veraltet)
      scaffoldBackgroundColor: scheme.surface,
      // leiste oben: gleiche farbe wie der hintergrund, titel links
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        centerTitle: false,
      ),
      // karten: leicht abgesetzte fläche statt schatten, ohne außenabstand
      // (den abstand bestimmt der screen selbst)
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      // eingabefelder: gefüllt und umrandet, gut erkennbar
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: radius),
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
      ),
      // knöpfe: mindestens 48 hoch -> gut mit dem daumen zu treffen
      // (`fromHeight` = volle breite, wenn der platz es zulässt)
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      // hinweise unten schweben über dem inhalt, statt ihn zu verdecken
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
