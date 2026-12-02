import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/event_model.dart';
import '../../../core/models/status_message_model.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../event/data/event_failure.dart';

/// (Enrico) quick-status: kurze meldungen an die ganze gruppe zum termin.
/// - z. b. „pünktlich“, „+15 min“, „fahre los“ oder ein eigener kurzer text
/// - statt eines vollen chats: am spieleabend geht es nur um kurze infos,
///   ein antippen reicht, und niemand muss lange nachrichten lesen
///
/// technisch:
/// - repository = die einzige stelle, die mit firestore über
///   statusmeldungen spricht
/// - meldungen liegen beim termin: `/events/{eventId}/statusMessages/{id}`
///   -> alle meldungen eines abends liegen gesammelt an einer stelle,
///      die abfrage „meldungen zu diesem termin“ ist dadurch einfach
/// - fehler kommen als [EventFailure]; deren text zeigt die app direkt an
///   (dieselbe fehlerart wie bei terminen, weil es immer um einen termin geht)
class StatusRepository {
  /// [clock] liefert „jetzt“; tests übergeben eine feste uhrzeit.
  StatusRepository(this._firestore, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final FirebaseFirestore _firestore;
  final DateTime Function() _now;

  /// so viele meldungen zeigt der verlauf höchstens an
  /// - an einem abend kommen selten mehr als eine handvoll zusammen
  /// - die grenze schützt trotzdem davor, versehentlich riesige mengen zu laden
  static const _maxVisibleMessages = 50;

  CollectionReference<Map<String, dynamic>> _messagesOf(String eventId) =>
      _firestore.collection('events').doc(eventId).collection('statusMessages');

  /// die neuesten meldungen eines termins, neueste zuerst, live.
  /// - live = ein stream: schickt jemand etwas, erscheint es sofort bei allen
  Stream<List<StatusMessageModel>> watchMessages(String eventId) {
    return _messagesOf(eventId)
        .orderBy('createdAt', descending: true)
        .limit(_maxVisibleMessages)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => StatusMessageModel.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  /// sendet eine meldung an alle.
  ///
  /// prüft vorher:
  /// - text ist nicht leer (leerzeichen am rand zählen nicht)
  /// - text ist höchstens 140 zeichen lang -> es soll kurz bleiben
  /// - der abend ist noch nicht vorbei
  ///   -> danach braucht niemand mehr „komme später“
  ///
  /// zeitpunkt = uhr des handys, nicht die zeit des servers
  /// - ein server-zeitstempel ist direkt nach dem senden auf dem eigenen
  ///   handy noch leer
  /// - die eigene meldung würde in der nach zeit sortierten liste dann kurz
  ///   fehlen oder springen
  Future<void> send({
    required EventModel event,
    required String userId,
    required String userName,
    required String text,
  }) async {
    final trimmedText = text.trim();
    if (trimmedText.isEmpty) {
      throw const EventFailure('Bitte einen Text eingeben.');
    }
    if (trimmedText.length > StatusMessageModel.maxLength) {
      throw const EventFailure(
        'Höchstens ${StatusMessageModel.maxLength} Zeichen.',
      );
    }
    final isEventOver = event.status == EventStatus.completed;
    if (isEventOver) {
      throw const EventFailure('Der Abend ist schon vorbei.');
    }

    // `doc()` ohne id erzeugt ein neues dokument mit zufälliger id
    final newDoc = _messagesOf(event.id).doc();
    final message = StatusMessageModel(
      id: newDoc.id,
      userId: userId,
      userName: userName,
      text: trimmedText,
      createdAt: _now(),
    );
    await newDoc.set(message.toMap());
  }
}

final statusRepositoryProvider = Provider<StatusRepository>(
  (ref) => StatusRepository(ref.watch(firestoreProvider)),
);

/// meldungen eines termins, live.
/// - `family` = eine eigene provider-instanz je termin-id
///   -> `ref.watch(statusMessagesProvider(eventId))` liefert genau die
///      meldungen dieses termins
final statusMessagesProvider =
    StreamProvider.family<List<StatusMessageModel>, String>(
      (ref, eventId) =>
          ref.watch(statusRepositoryProvider).watchMessages(eventId),
    );
