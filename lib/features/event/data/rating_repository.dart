import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/models/event_model.dart';
import '../../../core/models/firestore_converters.dart';
import '../../../core/models/rating_model.dart';
import '../../../core/models/rating_summary_model.dart';
import 'event_failure.dart';

/// Alles rund um Bewertungen abgeschlossener Spieleabende.
/// - Bewertungen liegen unter `/events/{eventId}/ratings/{userId}`
///   -> die Dokument-ID ist die Nutzer-ID, doppeltes Bewerten ist technisch
///      ausgeschlossen
/// - Regeln werden hier vor dem Schreiben geprüft und zusätzlich von den
///   Security Rules auf dem Server
class RatingRepository {
  /// [clock] liefert „jetzt“; Tests übergeben eine feste Uhrzeit.
  RatingRepository(this._firestore, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final FirebaseFirestore _firestore;
  final DateTime Function() _now;

  DocumentReference<Map<String, dynamic>> _ratingDoc(
    String eventId,
    String userId,
  ) => _firestore
      .collection('events')
      .doc(eventId)
      .collection('ratings')
      .doc(userId);

  DocumentReference<Map<String, dynamic>> _summaryDoc(String eventId) =>
      _firestore
          .collection('events')
          .doc(eventId)
          .collection('ratingSummary')
          .doc(RatingSummaryModel.docId);

  /// hat dieser Nutzer den Termin bereits bewertet? Live.
  Stream<bool> watchHasRated(String eventId, String userId) {
    return _ratingDoc(eventId, userId).snapshots().map((doc) => doc.exists);
  }

  /// speichert die Bewertung des Nutzers für den Termin.
  ///
  /// prüft vorher:
  /// - alle drei Werte liegen zwischen 1 und 5
  /// - der Termin ist abgeschlossen
  /// - der Nutzer ist nicht der Gastgeber des Termins
  /// - der Nutzer hat noch nicht bewertet
  Future<void> submitRating({
    required EventModel event,
    required String reviewerId,
    required int hostRating,
    required int foodRating,
    required int eveningRating,
  }) async {
    final allValid = [
      hostRating,
      foodRating,
      eveningRating,
    ].every(RatingModel.isValidStars);
    if (!allValid) {
      throw const EventFailure('Bitte jede Kategorie mit 1 bis 5 Sternen.');
    }
    if (event.status != EventStatus.completed) {
      throw const EventFailure(
        'Nur abgeschlossene Abende lassen sich bewerten.',
      );
    }
    if (event.hostId == reviewerId) {
      throw const EventFailure('Den eigenen Abend kannst du nicht bewerten.');
    }

    final ratingDoc = _ratingDoc(event.id, reviewerId);
    if ((await ratingDoc.get()).exists) {
      throw const EventFailure('Du hast diesen Abend schon bewertet.');
    }

    final now = _now();
    final rating = RatingModel(
      hostRating: hostRating,
      foodRating: foodRating,
      eveningRating: eveningRating,
      reviewerId: reviewerId,
      createdAt: now,
    );

    // Bewertung und Zusammenfassung in einem Batch (atomar) schreiben
    // - `increment` addiert auf dem Server: gleichzeitige Bewertungen
    //   überschreiben sich nicht gegenseitig
    // - `merge`: legt die Zusammenfassung bei der ersten Bewertung an
    final batch = _firestore.batch()
      ..set(ratingDoc, rating.toMap())
      ..set(_summaryDoc(event.id), {
        'count': FieldValue.increment(1),
        'hostSum': FieldValue.increment(hostRating),
        'foodSum': FieldValue.increment(foodRating),
        'eveningSum': FieldValue.increment(eveningRating),
        'updatedAt': dateToFirestore(now),
      }, SetOptions(merge: true));
    await batch.commit();
  }

  /// Zusammenfassung aller Bewertungen des Termins. Live; ohne Bewertungen
  /// [RatingSummaryModel.empty].
  Stream<RatingSummaryModel> watchRatingSummary(String eventId) {
    return _summaryDoc(eventId).snapshots().map(
      (doc) => doc.exists
          ? RatingSummaryModel.fromMap(doc.data()!)
          : RatingSummaryModel.empty,
    );
  }
}
