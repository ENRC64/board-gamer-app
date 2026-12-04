import 'package:board_gamer_app/core/models/event_model.dart';
import 'package:board_gamer_app/core/models/game_vote_model.dart';
import 'package:board_gamer_app/features/event/data/event_failure.dart';
import 'package:board_gamer_app/features/event/domain/event_utils.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore-Zugriff auf die Spielstimmen eines Termins
/// (`events/{eventId}/gameVotes/{userId}_{suggestionId}`).
class GameVoteRepository {
  const GameVoteRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _votes(String eventId) =>
      _db.collection('events').doc(eventId).collection('gameVotes');

  Stream<List<GameVoteModel>> watchForEvent(String eventId) {
    return _votes(eventId).snapshots().map(
      (snapshot) => snapshot.docs
          .map((doc) => GameVoteModel.fromMap(eventId, doc.data()))
          .toList(),
    );
  }

  /// Gibt die Stimmen des Users ab: [choices] bildet Spiel-ID auf Zustimmung
  /// (true) oder Ablehnung (false) ab. Nur solange das Voting offen ist.
  Future<void> submit({
    required String eventId,
    required String userId,
    required Map<String, bool> choices,
    required DateTime now,
  }) async {
    try {
      await _requireOpenVoting(eventId, now);
      final batch = _db.batch();
      for (final entry in choices.entries) {
        final vote = GameVoteModel(
          eventId: eventId,
          suggestionId: entry.key,
          userId: userId,
          approve: entry.value,
          createdAt: null,
        );
        batch.set(
          _votes(eventId).doc(GameVoteModel.docId(userId, entry.key)),
          vote.toCreateMap(),
        );
      }
      await batch.commit();
    } on FirebaseException {
      throw const EventFailure(
        'Abstimmen nicht möglich. '
        'Verbindung und Berechtigung prüfen und erneut versuchen.',
      );
    }
  }

  /// Nimmt alle eigenen Stimmen zurück (nur solange das Voting offen ist).
  Future<void> reset({
    required String eventId,
    required String userId,
    required DateTime now,
  }) async {
    try {
      await _requireOpenVoting(eventId, now);
      final own = await _votes(eventId)
          .where('userId', isEqualTo: userId)
          .get();
      final batch = _db.batch();
      for (final doc in own.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    } on FirebaseException {
      throw const EventFailure(
        'Zurücksetzen nicht möglich. '
        'Verbindung und Berechtigung prüfen und erneut versuchen.',
      );
    }
  }

  Future<void> _requireOpenVoting(String eventId, DateTime now) async {
    final snapshot = await _db.collection('events').doc(eventId).get();
    final data = snapshot.data();
    if (data == null) {
      throw const EventFailure('Der Termin existiert nicht mehr.');
    }
    if (!isVotingOpen(EventModel.fromMap(eventId, data), now)) {
      throw const EventFailure('Das Voting ist nicht mehr offen.');
    }
  }
}
