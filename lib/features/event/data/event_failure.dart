/// (Enrico) ein fehler, der für die nutzer gedacht ist, z. b. „der termin
/// muss in der zukunft liegen“.
/// - entsteht, wenn eine regel rund um termine verletzt wird (falscher
///   gastgeber, datum in der vergangenheit, termin schon vorbei …)
/// - der text ist schon fertig formuliert und kann direkt in der app
///   erscheinen
///
/// technisch:
/// - `implements Exception` -> lässt sich mit `throw` auslösen und mit
///   `try`/`catch` bzw. `AsyncValue.guard` abfangen
/// - das repository wirft ihn, der controller fängt ihn, der screen zeigt
///   `toString()` als hinweis unten an
/// - `toString()` liefert nur den text, ohne „Exception:“ davor
///   -> die meldung sieht in der app sauber aus
/// - wird auch für statusmeldungen genutzt, weil es dort ebenfalls um
///   einen termin geht
class EventFailure implements Exception {
  const EventFailure(this.message);

  /// fertiger deutscher text für die anzeige
  final String message;

  @override
  String toString() => message;
}
