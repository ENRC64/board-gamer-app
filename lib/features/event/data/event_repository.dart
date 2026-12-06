import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/models/event_model.dart';
import '../../../core/models/user_model.dart';
import '../../food/domain/food_reminder.dart';
import '../domain/host_rotation.dart';
import 'event_failure.dart';

/// (Enrico) alles rund um die spieltermine: lesen, anlegen, ändern, absagen.
/// - ein termin = ein spieleabend bei einem mitglied zu hause
/// - es gibt immer höchstens einen kommenden termin, die gruppe trifft sich
///   reihum, und nur der gastgeber darf seinen termin ändern
///
/// technisch:
/// - repository = die einzige stelle, die mit firestore über termine spricht
///   -> screens kennen firestore nicht, sie rufen nur diese methoden auf
///   -> in tests lässt sich firestore durch eine attrappe ersetzen
/// - termine liegen in firestore unter `/events/{id}`
/// - alle regeln werden hier vor dem schreiben geprüft
///   -> verstößt etwas dagegen, kommt eine [EventFailure] mit einem text,
///      den die app direkt anzeigen kann
/// - die wichtigsten regeln prüfen die security rules auf dem server noch
///   einmal -> eine manipulierte app kann sie nicht umgehen
class EventRepository {
  /// [clock] liefert „jetzt“; tests übergeben eine feste uhrzeit, damit
  /// prüfungen wie „liegt in der zukunft“ immer gleich ausgehen.
  EventRepository(this._firestore, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final FirebaseFirestore _firestore;
  final DateTime Function() _now;

  CollectionReference<Map<String, dynamic>> get _events =>
      _firestore.collection('events');

  /// status, die als „kommender termin“ zählen: geplant oder läuft gerade.
  static final _upcomingStatusNames = [
    EventStatus.planned.name,
    EventStatus.active.name,
  ];

  // ---------------------------------------------------------------------------
  // lesen
  // ---------------------------------------------------------------------------

  /// der nächste termin (geplant oder läuft gerade), live.
  /// - `null`, wenn es keinen gibt
  /// - live = ein stream: ändert jemand den termin, kommt sofort der neue
  ///   stand, und die startseite zeichnet sich neu
  /// - sortiert wird in der app statt in firestore
  ///   -> filter auf `status` + sortierung nach `date` bräuchte in firestore
  ///      einen extra angelegten index
  ///   -> es gibt sowieso höchstens einen kommenden termin, die liste ist
  ///      also winzig
  Stream<EventModel?> watchNextEvent() {
    return _events
        .where('status', whereIn: _upcomingStatusNames)
        .snapshots()
        .map((snapshot) {
          final upcoming = _toEvents(snapshot)
            ..sort((a, b) => a.date.compareTo(b.date));
          return upcoming.isEmpty ? null : upcoming.first;
        });
  }

  /// alle abgeschlossenen termine, neueste zuerst, live.
  /// - gebraucht für die gastgeber-reihenfolge und den verlauf
  Stream<List<EventModel>> watchPastEvents() {
    return _events
        .where('status', isEqualTo: EventStatus.completed.name)
        .snapshots()
        .map(
          (snapshot) =>
              _toEvents(snapshot)..sort((a, b) => b.date.compareTo(a.date)),
        );
  }

  /// Alle geplanten Termine, nach Datum aufsteigend (Zuordnungsdialog).
  Stream<List<EventModel>> watchPlannedEvents() {
    return _events
        .where('status', isEqualTo: EventStatus.planned.name)
        .snapshots()
        .map(
          (query) =>
              query.docs.map((d) => EventModel.fromMap(d.id, d.data())).toList()
                ..sort((a, b) => a.date.compareTo(b.date)),
        );
  }

  // ---------------------------------------------------------------------------
  // ändern
  // ---------------------------------------------------------------------------

  /// legt den nächsten termin an.
  ///
  /// prüft vorher, in dieser reihenfolge:
  /// - datum liegt in der zukunft
  /// - es gibt noch keinen kommenden termin
  ///   -> die gruppe trifft sich immer nur zu einem abend
  /// - der angemeldete nutzer ist laut reihenfolge der nächste gastgeber
  ///   -> nicht jeder kann einfach einen termin bei sich ansetzen
  /// - der gastgeber hat eine adresse im profil
  ///   -> sonst weiß niemand, wohin
  ///
  /// die adresse wird in den termin kopiert, nicht nur verlinkt
  /// -> zieht der gastgeber später um, stimmt der alte termin trotzdem noch
  Future<EventModel> createNextEvent({
    required String currentUserId,
    required DateTime date,
  }) async {
    final now = _now();
    _requireFuture(date, now);
    await _requireNoUpcomingEvent();

    final host = calculateNextHost(
      await _loadMembers(),
      await _loadCompletedEvents(),
    );
    if (host == null) {
      throw const EventFailure('Es sind noch keine Mitglieder registriert.');
    }
    if (host.uid != currentUserId) {
      throw EventFailure('Den nächsten Termin legt ${host.displayName} fest.');
    }
    if (!host.hasAddress) {
      throw const EventFailure(
        'Bitte zuerst im Profil deine Adresse eintragen.',
      );
    }

    // `doc()` ohne id erzeugt ein neues dokument mit zufälliger id
    final newDoc = _events.doc();
    final event = EventModel(
      id: newDoc.id,
      date: date,
      hostId: host.uid,
      hostName: host.displayName,
      address: host.address,
      createdAt: now,
      // frist der essensabstimmung, normalerweise 48 h vor dem termin
      foodVotingDeadline: FoodReminderRules.defaultDeadline(date, now),
    );
    await newDoc.set(event.toMap());
    return event;
  }

  /// schaltet den status eine stufe weiter: geplant -> läuft -> abgeschlossen.
  /// - nur der gastgeber, er leitet den abend
  /// - nur vorwärts: ein beendeter abend wird nicht wieder „laufend“
  ///   -> sonst würden bewertungen und reihenfolge durcheinanderkommen
  Future<void> updateStatus({
    required String eventId,
    required EventStatus next,
    required String currentUserId,
  }) async {
    final event = await _load(eventId);
    _requireHost(event, currentUserId);
    if (!event.status.canTransitionTo(next)) {
      throw const EventFailure('Dieser Statuswechsel ist nicht erlaubt.');
    }
    await _events.doc(eventId).update({'status': next.name});
  }

  /// verschiebt einen geplanten termin.
  /// - nur der gastgeber, nur solange der abend noch nicht begonnen hat
  /// - die frist der essensabstimmung wandert mit (wieder 48 h vorher)
  ///   -> sonst läge sie evtl. nach dem neuen termin
  Future<void> updateDate({
    required String eventId,
    required DateTime date,
    required String currentUserId,
  }) async {
    final event = await _load(eventId);
    _requireHost(event, currentUserId);
    _requirePlanned(event);
    final now = _now();
    _requireFuture(date, now);

    await _events.doc(eventId).update({
      'date': Timestamp.fromDate(date),
      'foodVotingDeadline': Timestamp.fromDate(
        FoodReminderRules.defaultDeadline(date, now),
      ),
    });
  }

  /// Sagt einen geplanten Termin ab; Zuordnungen bleiben als Historie erhalten.
  /// - nur der gastgeber, nur solange der abend noch nicht begonnen hat
  Future<void> cancelEvent({
    required String eventId,
    required String currentUserId,
  }) async {
    final event = await _load(eventId);
    _requireHost(event, currentUserId);
    _requirePlanned(event);
    await _events.doc(eventId).update({'status': EventStatus.cancelled.name});
  }

  /// Setzt oder löscht die Frist der Spieleabstimmung (nur Gastgeber).
  Future<void> updateVotingDeadline({
    required String eventId,
    required DateTime? deadline,
    required String currentUserId,
  }) async {
    final event = await _load(eventId);
    _requireHost(event, currentUserId);
    if (deadline == null) _requirePlanned(event);
    await _events.doc(eventId).update({'votingDeadline': deadline});
  }

  /// ändert die frist der essensabstimmung.
  /// - nur der gastgeber, nur solange der termin geplant ist
  /// - die frist muss in der zukunft und vor dem termin liegen
  ///   -> sonst könnte niemand mehr wählen bzw. wäre beim essen noch offen
  /// - steht das ergebnis schon fest, bleibt es dabei
  ///   -> eine neue frist würde sonst eine beendete abstimmung wieder öffnen
  Future<void> updateFoodVotingDeadline({
    required String eventId,
    required DateTime deadline,
    required String currentUserId,
  }) async {
    final event = await _load(eventId);
    _requireHost(event, currentUserId);
    _requirePlanned(event);
    if (!deadline.isAfter(_now())) {
      throw const EventFailure('Die Frist muss in der Zukunft liegen.');
    }
    if (!deadline.isBefore(event.date)) {
      throw const EventFailure('Die Frist muss vor dem Termin liegen.');
    }
    if (event.selectedFoodCategory != null) {
      throw const EventFailure('Das Essen steht schon fest.');
    }

    await _events.doc(eventId).update({
      'foodVotingDeadline': Timestamp.fromDate(deadline),
    });
  }

  // ---------------------------------------------------------------------------
  // hilfsfunktionen
  // ---------------------------------------------------------------------------

  /// wandelt die dokumente einer firestore-abfrage in [EventModel]s um.
  List<EventModel> _toEvents(QuerySnapshot<Map<String, dynamic>> snapshot) {
    return snapshot.docs
        .map((doc) => EventModel.fromMap(doc.id, doc.data()))
        .toList();
  }

  Future<List<UserModel>> _loadMembers() async {
    final snapshot = await _firestore.collection('users').get();
    return snapshot.docs
        .map((doc) => UserModel.fromMap(doc.id, doc.data()))
        .toList();
  }

  Future<List<EventModel>> _loadCompletedEvents() async {
    final snapshot = await _events
        .where('status', isEqualTo: EventStatus.completed.name)
        .get();
    return _toEvents(snapshot);
  }

  /// lädt einen termin einmalig (kein stream).
  Future<EventModel> _load(String eventId) async {
    final snapshot = await _events.doc(eventId).get();
    final data = snapshot.data();
    if (data == null) {
      // z. b. wurde der termin inzwischen auf einem anderen handy abgesagt
      throw const EventFailure('Der Termin existiert nicht mehr.');
    }
    return EventModel.fromMap(snapshot.id, data);
  }

  void _requireFuture(DateTime date, DateTime now) {
    if (!date.isAfter(now)) {
      throw const EventFailure('Der Termin muss in der Zukunft liegen.');
    }
  }

  /// `limit(1)`: es reicht zu wissen, ob es überhaupt einen gibt.
  Future<void> _requireNoUpcomingEvent() async {
    final upcoming = await _events
        .where('status', whereIn: _upcomingStatusNames)
        .limit(1)
        .get();
    if (upcoming.docs.isNotEmpty) {
      throw const EventFailure('Es gibt bereits einen kommenden Termin.');
    }
  }

  void _requireHost(EventModel event, String currentUserId) {
    if (event.hostId != currentUserId) {
      throw const EventFailure('Nur der Gastgeber kann das ändern.');
    }
  }

  void _requirePlanned(EventModel event) {
    if (event.status != EventStatus.planned) {
      throw const EventFailure('Nur geplante Termine können geändert werden.');
    }
  }
}

// // -----------------------------------------------------------------------------
// // provider: so kommen screens an das repository und an die live-daten
// // -----------------------------------------------------------------------------

// final eventRepositoryProvider = Provider<EventRepository>(
//   (ref) => EventRepository(ref.watch(firestoreProvider)),
// );

// /// der nächste termin, live.
// final nextEventProvider = StreamProvider<EventModel?>(
//   (ref) => ref.watch(eventRepositoryProvider).watchNextEvent(),
// );

// /// abgeschlossene termine, live.
// final pastEventsProvider = StreamProvider<List<EventModel>>(
//   (ref) => ref.watch(eventRepositoryProvider).watchPastEvents(),
// );

// /// wer laut reihenfolge den nächsten termin ausrichtet.
// /// - die startseite zeigt damit „als nächstes lädt … ein“
// ///
// /// braucht zwei live-quellen: mitglieder und abgeschlossene termine.
// /// jede davon kann gerade laden, einen fehler haben oder fertig sein.
// /// daraus wird ein gemeinsamer zustand:
// /// - eine quelle hat einen fehler -> fehler weitergeben
// /// - eine quelle lädt noch -> „lädt“
// /// - beide fertig -> gastgeber berechnen
// ///
// /// das `!` heißt „ist hier sicher nicht null“: wer `hasError` ist, hat
// /// auch einen fehler und einen stacktrace.
// final nextHostProvider = Provider<AsyncValue<UserModel?>>((ref) {
//   final members = ref.watch(allUsersProvider);
//   final pastEvents = ref.watch(pastEventsProvider);

//   if (members.hasError) {
//     return AsyncError(members.error!, members.stackTrace!);
//   }
//   if (pastEvents.hasError) {
//     return AsyncError(pastEvents.error!, pastEvents.stackTrace!);
//   }
//   if (!members.hasValue || !pastEvents.hasValue) return const AsyncLoading();

//   return AsyncData(calculateNextHost(members.value!, pastEvents.value!));
// });
