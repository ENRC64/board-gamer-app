import 'package:board_gamer_app/core/models/event_game_link_model.dart';
import 'package:board_gamer_app/core/models/event_model.dart';
import 'package:board_gamer_app/core/models/game_suggestion_usage.dart';
import 'package:board_gamer_app/core/providers/firebase_providers.dart';
import 'package:board_gamer_app/features/event/data/event_failure.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Firestore-Zugriff auf Terminzuordnungen und den Usage-Zähler.
/// Zuordnung und Zähler werden gemeinsam in einer Transaktion aktualisiert.
class EventGameLinkRepository {
  const EventGameLinkRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _events =>
      _db.collection('events');

  CollectionReference<Map<String, dynamic>> get _suggestions =>
      _db.collection('gameSuggestions');

  CollectionReference<Map<String, dynamic>> get _usage =>
      _db.collection('gameSuggestionUsage');

  CollectionReference<Map<String, dynamic>> _eventLinks(String eventId) =>
      _events.doc(eventId).collection('assignedGameSuggestions');

  Stream<List<EventGameLinkModel>> watchForEvent(String eventId) {
    return _eventLinks(eventId).snapshots().map(
      (snapshot) =>
          snapshot.docs
              .map((doc) => EventGameLinkModel.fromMap(eventId, doc.data()))
              .toList()
            ..sort((a, b) => a.suggestionId.compareTo(b.suggestionId)),
    );
  }

  /// Collection-group-Abfrage für die Zuordnungen eines globalen Vorschlags.
  Stream<List<EventGameLinkModel>> watchForSuggestion(String suggestionId) {
    return _db
        .collectionGroup('assignedGameSuggestions')
        .where('suggestionId', isEqualTo: suggestionId)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs
                  .map(
                    (doc) => EventGameLinkModel.fromMap(
                      doc.reference.parent.parent!.id,
                      doc.data(),
                    ),
                  )
                  .toList()
                ..sort((a, b) => a.eventId.compareTo(b.eventId)),
        );
  }

  Stream<GameSuggestionUsage> watchUsage(String suggestionId) {
    return _usage
        .doc(suggestionId)
        .snapshots()
        .map(
          (snapshot) =>
              GameSuggestionUsage.fromMap(suggestionId, snapshot.data()),
        );
  }

  /// Ordnet ein Spiel einem geplanten Termin zu (höchstens einmal pro Paar).
  Future<void> link({
    required String eventId,
    required String suggestionId,
    required String userId,
  }) async {
    try {
      final eventRef = _events.doc(eventId);
      final suggestionRef = _suggestions.doc(suggestionId);
      final linkRef = _eventLinks(eventId).doc(suggestionId);
      final usageRef = _usage.doc(suggestionId);

      await _db.runTransaction((transaction) async {
        final eventSnapshot = await transaction.get(eventRef);
        final suggestionSnapshot = await transaction.get(suggestionRef);
        final linkSnapshot = await transaction.get(linkRef);
        final usageSnapshot = await transaction.get(usageRef);

        _requirePlannedEvent(eventSnapshot.data());
        if (!suggestionSnapshot.exists) {
          throw const EventFailure('Der Vorschlag existiert nicht mehr.');
        }
        if (linkSnapshot.exists) {
          throw const EventFailure(
            'Das Spiel ist diesem Termin schon zugeordnet.',
          );
        }

        final count = _usageCount(usageSnapshot.data());
        final link = EventGameLinkModel(
          eventId: eventId,
          suggestionId: suggestionId,
          assignedByUserId: userId,
          createdAt: null,
        );
        transaction.set(linkRef, link.toCreateMap());
        transaction.set(usageRef, {
          'assignedEventCount': count + 1,
          'lastEventId': eventId,
          'lastOperation': 'assign',
        });
      });
    } on FirebaseException {
      throw const EventFailure(
        'Zuordnen nicht möglich. '
        'Verbindung und Berechtigung prüfen und erneut versuchen.',
      );
    }
  }

  /// Entfernt eine eigene Zuordnung; der globale Vorschlag bleibt bestehen.
  Future<void> unlink({
    required String eventId,
    required String suggestionId,
    required String userId,
  }) async {
    try {
      final eventRef = _events.doc(eventId);
      final linkRef = _eventLinks(eventId).doc(suggestionId);
      final usageRef = _usage.doc(suggestionId);

      await _db.runTransaction((transaction) async {
        final eventSnapshot = await transaction.get(eventRef);
        final linkSnapshot = await transaction.get(linkRef);
        final usageSnapshot = await transaction.get(usageRef);

        _requirePlannedEvent(eventSnapshot.data());
        final linkData = linkSnapshot.data();
        if (linkData == null) return;
        if (linkData['assignedByUserId'] != userId) {
          throw const EventFailure(
            'Nur der User, der das Spiel zugeordnet hat, kann es entfernen.',
          );
        }
        final count = _usageCount(usageSnapshot.data());
        if (count < 1) {
          throw const EventFailure(
            'Der Zuordnungszähler ist ungültig. Bitte Support kontaktieren.',
          );
        }

        transaction.delete(linkRef);
        transaction.update(usageRef, {
          'assignedEventCount': count - 1,
          'lastEventId': eventId,
          'lastOperation': 'remove',
        });
      });
    } on FirebaseException {
      throw const EventFailure(
        'Entfernen nicht möglich. '
        'Verbindung und Berechtigung prüfen und erneut versuchen.',
      );
    }
  }

  static int _usageCount(Map<String, dynamic>? data) {
    final rawCount = data?['assignedEventCount'];
    if (rawCount != null && (rawCount is! int || rawCount < 0)) {
      throw const EventFailure(
        'Der Zuordnungszähler ist ungültig. Bitte Support kontaktieren.',
      );
    }
    return rawCount as int? ?? 0;
  }

  static void _requirePlannedEvent(Map<String, dynamic>? data) {
    if (data == null) {
      throw const EventFailure('Der Termin existiert nicht mehr.');
    }
    if (EventStatus.fromName(data['status'] as String?) !=
        EventStatus.planned) {
      throw const EventFailure(
        'Nur geplanten Terminen können Spiele zugeordnet werden.',
      );
    }
  }
}

final eventGameLinkRepositoryProvider = Provider<EventGameLinkRepository>(
  (ref) => EventGameLinkRepository(ref.watch(firestoreProvider)),
);

/// Zuordnungen eines Termins, live.
final eventLinksProvider =
    StreamProvider.family<List<EventGameLinkModel>, String>(
      (ref, eventId) =>
          ref.watch(eventGameLinkRepositoryProvider).watchForEvent(eventId),
    );

/// Zuordnungen eines Spiels, live.
final suggestionLinksProvider =
    StreamProvider.family<List<EventGameLinkModel>, String>(
      (ref, suggestionId) => ref
          .watch(eventGameLinkRepositoryProvider)
          .watchForSuggestion(suggestionId),
    );

/// Usage-Zähler eines globalen Vorschlags, live.
final gameSuggestionUsageProvider =
    StreamProvider.family<GameSuggestionUsage, String>(
      (ref, suggestionId) =>
          ref.watch(eventGameLinkRepositoryProvider).watchUsage(suggestionId),
    );
