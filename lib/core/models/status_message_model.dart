import 'firestore_converters.dart';

/// (Enrico) eine kurze statusmeldung zum spieleabend, z. b. „+15 min“.
/// - damit sagen mitglieder schnell bescheid, ob sie pünktlich sind, später
///   kommen oder absagen müssen
/// - meist ein vorgefertigter text zum antippen, wahlweise ein eigener
///   kurzer text
///
/// technisch:
/// - model = reine datenklasse ohne firestore-zugriff
/// - gespeichert beim termin: `/events/{eventId}/statusMessages/{id}`
/// - [StatusMessageModel.fromMap] baut das objekt aus einem
///   firestore-dokument, [toMap] den rückweg
class StatusMessageModel {
  const StatusMessageModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.text,
    required this.createdAt,
  });

  /// id des firestore-dokuments
  final String id;

  /// wer die meldung geschickt hat (uid und anzeigename)
  /// - der name wird mitgespeichert, damit der verlauf ihn ohne extra
  ///   abfrage im profil anzeigen kann
  final String userId;
  final String userName;

  final String text;

  /// wann die meldung geschickt wurde (uhr des handys)
  final DateTime createdAt;

  /// höchstlänge für eigenen text: 140 zeichen
  /// - eine statusmeldung soll auf einen blick lesbar sein, kein chat
  static const maxLength = 140;

  /// vorgefertigte meldungen, erscheinen als knöpfe zum antippen
  /// - decken die häufigsten fälle am spieleabend ab
  /// - antippen geht schneller als tippen, gerade unterwegs
  static const presets = [
    'Pünktlich',
    '+15 Min',
    '+30 Min',
    'Fahre los',
    'Muss absagen',
  ];

  /// ersatzdatum, falls in firestore kein zeitpunkt steht
  /// - 1.1.1970 (zeitpunkt 0): sollte nie vorkommen; die meldung landet
  ///   dann ganz unten im verlauf, die app stürzt aber nicht ab
  static final _missingDate = DateTime.fromMillisecondsSinceEpoch(0);

  /// baut eine meldung aus einem firestore-dokument.
  /// - fehlende texte werden zu `''` -> kein absturz bei alten dokumenten
  factory StatusMessageModel.fromMap(String id, Map<String, dynamic> map) {
    // liest einen text; fehlt er oder ist er kein text -> leerer text
    String textOf(String key) => map[key] as String? ?? '';

    return StatusMessageModel(
      id: id,
      userId: textOf('userId'),
      userName: textOf('userName'),
      text: textOf('text'),
      createdAt: dateFromFirestore(map['createdAt']) ?? _missingDate,
    );
  }

  /// wandelt die meldung in eine `Map` zum speichern in firestore.
  /// - die id steht nicht drin, sie ist der name des dokuments
  Map<String, dynamic> toMap() => {
    'userId': userId,
    'userName': userName,
    'text': text,
    'createdAt': dateToFirestore(createdAt),
  };

  // gleichheit: zwei meldungen sind gleich, wenn alle felder gleich sind
  // - sonst vergleicht dart nur, ob es dasselbe objekt im speicher ist
  // - `hashCode` muss zu `==` passen: gleiche objekte -> gleicher hashcode

  @override
  bool operator ==(Object other) =>
      other is StatusMessageModel &&
      other.id == id &&
      other.userId == userId &&
      other.userName == userName &&
      other.text == text &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(id, userId, userName, text, createdAt);
}
