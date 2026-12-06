import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/event_model.dart';
import '../../../core/models/food_vote_model.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../event/data/event_failure.dart';
import '../../notifications/food_reminders.dart';
import '../domain/food_voting.dart';

/// (Enrico) essensabstimmung: stimmen lesen und die eigene stimme abgeben.
/// - jedes mitglied wählt pro termin eine essensrichtung
/// - erneutes wählen ändert die stimme, solange die frist läuft
///
/// technisch:
/// - repository = die einzige stelle, die mit firestore über
///   essensstimmen spricht
/// - stimmen liegen beim termin: `/events/{eventId}/foodVotes/{userId}`
///   -> dokument-id = uid: jedes mitglied hat höchstens eine stimme
/// - die erinnerung an die abstimmung (`food_reminders.dart`) schaut nur,
///   ob dieses dokument existiert -> nach dem wählen verschwindet sie
/// - fehler kommen als [EventFailure]; deren text zeigt die app direkt an
class FoodVoteRepository {
  /// [clock] liefert „jetzt“; tests übergeben eine feste uhrzeit.
  FoodVoteRepository(this._firestore, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final FirebaseFirestore _firestore;
  final DateTime Function() _now;

  CollectionReference<Map<String, dynamic>> _votesOf(String eventId) =>
      _firestore.collection('events').doc(eventId).collection('foodVotes');

  /// alle stimmen eines termins, live.
  /// - live = ein stream: wählt jemand, sehen es alle sofort
  Stream<List<FoodVoteModel>> watchVotes(String eventId) {
    return _votesOf(eventId).snapshots().map(
      (snapshot) => snapshot.docs
          .map((doc) => FoodVoteModel.fromMap(doc.id, doc.data()))
          .toList(),
    );
  }

  /// gibt die stimme von [userId] ab oder ändert sie.
  ///
  /// prüft vorher:
  /// - die richtung stammt aus der festen liste
  /// - die abstimmung ist noch offen (termin geplant, frist nicht vorbei)
  ///   -> der termin wird dafür frisch geladen, nicht der angezeigte stand
  ///      genommen: der gastgeber könnte die frist gerade geändert haben
  Future<void> castVote({
    required String eventId,
    required String userId,
    required String category,
  }) async {
    if (!FoodVoteModel.categories.contains(category)) {
      throw const EventFailure('Diese Essensrichtung gibt es nicht.');
    }
    final event = await _loadEvent(eventId);
    if (!FoodVoting.isOpen(event, _now())) {
      throw const EventFailure('Die Essensabstimmung ist schon beendet.');
    }

    final vote = FoodVoteModel(userId: userId, category: category);
    try {
      // `set` legt das dokument an oder überschreibt die alte stimme
      await _votesOf(eventId).doc(userId).set(vote.toMap());
    } on FirebaseException {
      // z. b. keine verbindung oder die rules lehnen ab (frist abgelaufen)
      throw const EventFailure(
        'Die Stimme konnte nicht gespeichert werden. Bitte erneut versuchen.',
      );
    }
  }

  /// speichert die gewählte essensrichtung als ergebnis am termin.
  /// - landet im feld `selectedFoodCategory`
  ///   -> der gastgeber wird darüber benachrichtigt
  ///      (`food_reminders.dart`) und kann einen lieferdienst aussuchen
  ///
  /// prüft vorher:
  /// - die richtung stammt aus der festen liste
  /// - der termin ist noch geplant
  /// - die abstimmung ist vorbei -> vorher steht noch nichts fest
  /// - es gibt noch kein ergebnis
  ///   -> steht es schon fest (z. b. hat ein anderes handy schneller
  ///      gespeichert), passiert nichts
  Future<void> saveResult({
    required String eventId,
    required String category,
  }) async {
    if (!FoodVoteModel.categories.contains(category)) {
      throw const EventFailure('Diese Essensrichtung gibt es nicht.');
    }
    final event = await _loadEvent(eventId);
    if (event.status != EventStatus.planned) {
      throw const EventFailure('Der Termin ist nicht mehr geplant.');
    }
    if (FoodVoting.isOpen(event, _now())) {
      throw const EventFailure('Die Essensabstimmung läuft noch.');
    }
    if (event.selectedFoodCategory != null) return;

    try {
      await _firestore.collection('events').doc(eventId).update({
        'selectedFoodCategory': category,
      });
    } on FirebaseException {
      throw const EventFailure(
        'Das Ergebnis konnte nicht gespeichert werden. Bitte erneut versuchen.',
      );
    }
  }

  /// lädt einen termin einmalig (kein stream).
  Future<EventModel> _loadEvent(String eventId) async {
    final snapshot = await _firestore.collection('events').doc(eventId).get();
    final data = snapshot.data();
    if (data == null) {
      throw const EventFailure('Der Termin existiert nicht mehr.');
    }
    return EventModel.fromMap(snapshot.id, data);
  }
}

/// - „jetzt“ kommt aus dem [nowProvider]; tests ersetzen ihn durch eine
///   feste zeit, damit die prüfung „frist schon vorbei?“ immer gleich ausgeht
final foodVoteRepositoryProvider = Provider<FoodVoteRepository>(
  (ref) => FoodVoteRepository(
    ref.watch(firestoreProvider),
    clock: ref.watch(nowProvider),
  ),
);

/// alle essensstimmen eines termins, live.
/// - `family` = eine eigene provider-instanz je termin-id
final foodVotesProvider = StreamProvider.family<List<FoodVoteModel>, String>(
  (ref, eventId) => ref.watch(foodVoteRepositoryProvider).watchVotes(eventId),
);
