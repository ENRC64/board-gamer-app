import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_converters.dart';

/// Stimme eines Users für ein dem Termin zugeordnetes Spiel (US-04).
/// [approve] true = Zustimmung (Kästchen gesetzt), false = Ablehnung.
/// Dokument-ID: `{userId}_{suggestionId}` (eine Stimme pro User und Spiel).
class GameVoteModel {
  const GameVoteModel({
    required this.eventId,
    required this.suggestionId,
    required this.userId,
    required this.approve,
    required this.createdAt,
  });

  final String eventId;
  final String suggestionId;
  final String userId;
  final bool approve;
  final DateTime? createdAt;

  static String docId(String userId, String suggestionId) =>
      '${userId}_$suggestionId';

  factory GameVoteModel.fromMap(String eventId, Map<String, dynamic> map) {
    return GameVoteModel(
      eventId: eventId,
      suggestionId: map['suggestionId'] as String? ?? '',
      userId: map['userId'] as String? ?? '',
      approve: map['approve'] as bool? ?? false,
      createdAt: dateFromFirestore(map['createdAt']),
    );
  }

  Map<String, dynamic> toCreateMap() => {
    'suggestionId': suggestionId,
    'userId': userId,
    'approve': approve,
    'createdAt': FieldValue.serverTimestamp(),
  };
}
