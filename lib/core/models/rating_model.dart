import 'firestore_converters.dart';

/// Bewertung eines abgeschlossenen Spieleabends durch ein Mitglied.
/// - drei Kategorien mit je 1 bis 5 Sternen: Gastgeber:in, Essen, Abend
///   allgemein
/// - gespeichert unter `/events/{eventId}/ratings/{reviewerId}`
///   -> die Dokument-ID ist die Nutzer-ID: jede:r bewertet einen Abend
///      höchstens einmal
class RatingModel {
  const RatingModel({
    required this.hostRating,
    required this.foodRating,
    required this.eveningRating,
    required this.reviewerId,
    required this.createdAt,
  });

  static const minStars = 1;
  static const maxStars = 5;

  final int hostRating;
  final int foodRating;
  final int eveningRating;
  final String reviewerId;
  final DateTime createdAt;

  /// ersatzdatum, falls in Firestore kein Zeitpunkt steht
  static final _missingDate = DateTime.fromMillisecondsSinceEpoch(0);

  /// gilt ein Wert als gültige Sternezahl?
  static bool isValidStars(int value) => value >= minStars && value <= maxStars;

  /// baut eine Bewertung aus einem Firestore-Dokument.
  factory RatingModel.fromMap(Map<String, dynamic> map) {
    int starsOf(String key) => (map[key] as num?)?.toInt() ?? 0;

    return RatingModel(
      hostRating: starsOf('hostRating'),
      foodRating: starsOf('foodRating'),
      eveningRating: starsOf('eveningRating'),
      reviewerId: map['reviewerId'] as String? ?? '',
      createdAt: dateFromFirestore(map['createdAt']) ?? _missingDate,
    );
  }

  Map<String, dynamic> toMap() => {
    'hostRating': hostRating,
    'foodRating': foodRating,
    'eveningRating': eveningRating,
    'reviewerId': reviewerId,
    'createdAt': dateToFirestore(createdAt),
  };

  @override
  bool operator ==(Object other) =>
      other is RatingModel &&
      other.hostRating == hostRating &&
      other.foodRating == foodRating &&
      other.eveningRating == eveningRating &&
      other.reviewerId == reviewerId &&
      other.createdAt == createdAt;

  @override
  int get hashCode =>
      Object.hash(hostRating, foodRating, eveningRating, reviewerId, createdAt);
}
