import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_converters.dart';

/// (Enrico) die stimme eines mitglieds in der essensabstimmung.
/// - vor jedem spieleabend wählt jedes mitglied seine lieblingsrichtung,
///   z. b. „italienisch“ oder „asiatisch“
/// - jedes mitglied hat genau eine stimme und kann sie bis zur frist ändern
///
/// technisch:
/// - model = reine datenklasse ohne firestore-zugriff
/// - gespeichert beim termin: `/events/{eventId}/foodVotes/{userId}`
///   - dokument-id = uid des mitglieds
///   -> pro mitglied gibt es höchstens ein dokument; erneutes wählen
///      überschreibt einfach die alte stimme
class FoodVoteModel {
  const FoodVoteModel({
    required this.userId,
    required this.category,
    this.updatedAt,
  });

  /// wer abgestimmt hat (gleichzeitig die dokument-id)
  final String userId;

  /// gewählte essensrichtung, einer der texte aus [categories]
  final String category;

  /// wann zuletzt gewählt wurde (zeit des servers)
  /// - direkt nach dem speichern noch `null`, bis der server antwortet
  final DateTime? updatedAt;

  /// feste auswahl an essensrichtungen
  /// - feste liste statt freitext: sonst zählen „italienisch“, „italiener“
  ///   und „pizza“ als drei verschiedene stimmen
  /// - dieselbe liste steht in den security rules (`firestore.rules`)
  ///   -> wer hier etwas ändert, muss es dort mitändern
  static const categories = [
    'Italienisch',
    'Griechisch',
    'Türkisch',
    'Asiatisch',
    'Indisch',
    'Mexikanisch',
    'Burger',
  ];

  /// baut eine stimme aus einem firestore-dokument.
  /// - die uid steht im dokumentnamen, darum kommt sie als eigener parameter
  /// - fehlende richtung -> `''`, kein absturz bei kaputten dokumenten
  factory FoodVoteModel.fromMap(String userId, Map<String, dynamic> map) {
    return FoodVoteModel(
      userId: userId,
      category: map['category'] as String? ?? '',
      updatedAt: dateFromFirestore(map['updatedAt']),
    );
  }

  /// wandelt die stimme in eine `Map` zum speichern in firestore.
  /// - `updatedAt` setzt der server selbst (`serverTimestamp`)
  ///   -> die security rules können so prüfen, dass vor der frist
  ///      gewählt wurde; die uhr des handys könnte man verstellen
  Map<String, dynamic> toMap() => {
    'userId': userId,
    'category': category,
    'updatedAt': FieldValue.serverTimestamp(),
  };
}
