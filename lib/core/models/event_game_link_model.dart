import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_converters.dart';

/// Zuordnung eines globalen Spielvorschlags zu einem Termin (US-04).
/// [assignedByUserId] ist der User, der genau diese Zuordnung angelegt hat – nicht
/// zwingend der Ersteller des Spielvorschlags.
class EventGameLinkModel {
  const EventGameLinkModel({
    required this.eventId,
    required this.suggestionId,
    required this.assignedByUserId,
    required this.createdAt,
  });

  final String eventId;
  final String suggestionId;
  final String assignedByUserId;
  final DateTime? createdAt;

  String get id => suggestionId;

  factory EventGameLinkModel.fromMap(String eventId, Map<String, dynamic> map) {
    return EventGameLinkModel(
      eventId: eventId,
      suggestionId: map['suggestionId'] as String? ?? '',
      assignedByUserId: map['assignedByUserId'] as String? ?? '',
      createdAt: dateFromFirestore(map['createdAt']),
    );
  }

  Map<String, dynamic> toCreateMap() => {
    'suggestionId': suggestionId,
    'assignedByUserId': assignedByUserId,
    'createdAt': FieldValue.serverTimestamp(),
  };

  @override
  bool operator ==(Object other) =>
      other is EventGameLinkModel &&
      other.eventId == eventId &&
      other.suggestionId == suggestionId &&
      other.assignedByUserId == assignedByUserId &&
      other.createdAt == createdAt;

  @override
  int get hashCode =>
      Object.hash(eventId, suggestionId, assignedByUserId, createdAt);
}
