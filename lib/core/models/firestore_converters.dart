import 'package:cloud_firestore/cloud_firestore.dart';

/// (Enrico) umwandeln von datum und uhrzeit zwischen app und firestore.
/// - firestore speichert zeitpunkte als eigenen typ `Timestamp`, die app
///   rechnet mit dart-`DateTime`
/// - diese beiden funktionen nutzen alle models, damit die umwandlung
///   überall gleich ist
///
/// liest einen zeitpunkt aus firestore, egal in welcher form er vorliegt.
/// - `switch` mit typen: je nachdem, was [value] ist, wird anders
///   umgewandelt
///   - `Timestamp` -> normalfall aus firestore
///   - `DateTime` -> schon passend (z. b. in tests)
///   - `String` -> text wie „2026-12-04T19:00“; ungültig -> `null`
///   - `int` -> millisekunden seit 1.1.1970
///   - `_` alles andere -> `null`
/// - `null` auch, wenn ein `serverTimestamp` noch nicht da ist: direkt
///   nach dem speichern kennt das eigene handy die serverzeit noch nicht
DateTime? dateFromFirestore(Object? value) {
  return switch (value) {
    Timestamp t => t.toDate(),
    DateTime d => d,
    String s => DateTime.tryParse(s),
    int ms => DateTime.fromMillisecondsSinceEpoch(ms),
    _ => null,
  };
}

/// wandelt ein `DateTime` in einen firestore-`Timestamp` zum speichern.
/// - `null` bleibt `null`
Timestamp? dateToFirestore(DateTime? value) =>
    value == null ? null : Timestamp.fromDate(value);
