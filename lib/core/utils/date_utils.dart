import 'package:intl/intl.dart';

/// (Enrico) datum und uhrzeit als deutschen text anzeigen.
/// - die app zeigt zeiten an vielen stellen: termin, countdown, verlauf
/// - alles hier an einer stelle -> überall dasselbe format, und eine
///   änderung (z. b. „uhr“ weglassen) passiert nur einmal
///
/// technisch:
/// - nur reine funktionen: datum rein, text raus
/// - „jetzt“ kommt als parameter -> in tests mit fester uhrzeit prüfbar
/// - nutzt das paket `intl` für monats- und wochentagsnamen
///   -> voraussetzung: `initializeDateFormatting('de_DE')` wurde beim start
///      aufgerufen (passiert in `main.dart`), sonst kennt `intl` die
///      deutschen namen nicht
/// - `abstract final class`: nur ein behälter für die funktionen, davon
///   wird nie ein objekt erzeugt
abstract final class AppDate {
  static const _locale = 'de_DE';

  /// z. b. „freitag, 4. dezember 2026“
  static String longDate(DateTime date) =>
      DateFormat('EEEE, d. MMMM y', _locale).format(date);

  /// z. b. „19:00 uhr“
  static String time(DateTime date) =>
      '${DateFormat.Hm(_locale).format(date)} Uhr';

  /// z. b. „04.12.2026, 19:00“
  static String short(DateTime date) =>
      DateFormat('dd.MM.y, HH:mm', _locale).format(date);

  /// z. B. „04.12.2026 19:00“
  static String dateTime(DateTime d) =>
      DateFormat('dd.MM.yyyy HH:mm', _locale).format(d);

  /// Countdown bis [target] als Text, z. B. „in 3 Tagen und 4 Stunden“.
  /// wie lange noch bis [target], z. b. „in 3 tagen und 4 stunden“.
  /// - nur die zwei größten einheiten -> genau genug, aber kurz lesbar
  ///   („in 3 tagen, 4 stunden und 12 minuten“ wäre unnötig lang)
  /// - ist die zweite einheit 0, fällt sie weg: „in 1 tag“ statt
  ///   „in 1 tag und 0 stunden“
  /// - weniger als eine minute (oder schon vorbei) -> „jetzt“
  static String countdown(DateTime target, DateTime now) {
    final remaining = target.difference(now);
    if (remaining.inMinutes < 1) return 'jetzt';

    // `%` = rest beim teilen
    // - `inHours` zählt alle stunden, auch die, die schon in ganzen tagen
    //   stecken; `% 24` lässt nur die übrigen stunden stehen
    // - beispiel: 76 stunden -> 3 tage, 76 % 24 = 4 stunden
    // - genauso `% 60` für die übrigen minuten
    final days = remaining.inDays;
    final hours = remaining.inHours % 24;
    final minutes = remaining.inMinutes % 60;

    final String largestUnit;
    final String? nextUnit;
    if (days > 0) {
      largestUnit = _withUnit(days, 'Tag', 'Tagen');
      nextUnit = hours > 0 ? _withUnit(hours, 'Stunde', 'Stunden') : null;
    } else if (hours > 0) {
      largestUnit = _withUnit(hours, 'Stunde', 'Stunden');
      nextUnit = minutes > 0 ? _withUnit(minutes, 'Minute', 'Minuten') : null;
    } else {
      largestUnit = _withUnit(minutes, 'Minute', 'Minuten');
      nextUnit = null;
    }

    return nextUnit == null
        ? 'in $largestUnit'
        : 'in $largestUnit und $nextUnit';
  }

  /// wie lange ist [then] her, z. b. „vor 5 min.“.
  /// - für den verlauf der statusmeldungen
  /// - kurze abkürzungen, weil der platz in der liste knapp ist
  /// - älter als ein tag -> festes datum, „vor 2 tagen“ hilft dann wenig
  static String ago(DateTime then, DateTime now) {
    final elapsed = now.difference(then);
    if (elapsed.inMinutes < 1) return 'gerade eben';
    if (elapsed.inHours < 1) return 'vor ${elapsed.inMinutes} Min.';
    if (elapsed.inDays < 1) return 'vor ${elapsed.inHours} Std.';
    return short(then);
  }

  /// zahl mit passender einheit: 1 -> „1 tag“, sonst -> „3 tagen“.
  static String _withUnit(int count, String singular, String plural) =>
      '$count ${count == 1 ? singular : plural}';
}

/// link, der die [address] in google maps öffnet (app, sonst browser).
/// - `Uri.https` setzt die adresse sicher in den link ein, auch mit
///   leerzeichen, kommas oder umlauten
/// - `api=1` ist das von google vorgegebene format für solche links
Uri mapsUri(String address) => Uri.https('www.google.com', '/maps/search/', {
  'api': '1',
  'query': address,
});
