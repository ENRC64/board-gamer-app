/// (Enrico) feste abstände der app: 4, 8, 16, 24, 32.
/// - alle abstände kommen aus dieser liste, statt jedes mal eine zahl zu
///   wählen -> die screens wirken gleichmäßig und aufgeräumt
/// - nur wenige stufen, die sich jeweils etwa verdoppeln -> unterschiede
///   sind klar erkennbar
///
/// technisch:
/// - `static const`: feste werte, die beim übersetzen eingesetzt werden
/// - namen wie bei kleidergrößen: xs (sehr klein) bis xl (sehr groß)
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}
