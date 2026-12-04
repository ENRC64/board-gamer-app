import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/event_model.dart';
import '../../../core/models/user_model.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../profile/data/user_repository.dart';
import '../domain/host_rotation.dart';
import 'event_repository.dart';

// -----------------------------------------------------------------------------
// provider: so kommen screens an das repository und an die live-daten
// -----------------------------------------------------------------------------

final eventRepositoryProvider = Provider<EventRepository>(
  (ref) => EventRepository(ref.watch(firestoreProvider)),
);

/// der nächste termin, live.
final nextEventProvider = StreamProvider<EventModel?>(
  (ref) => ref.watch(eventRepositoryProvider).watchNextEvent(),
);

/// Geplante Termine, live, nach Datum sortiert.
final plannedEventsProvider = StreamProvider<List<EventModel>>(
  (ref) => ref.watch(eventRepositoryProvider).watchPlannedEvents(),
);

/// abgeschlossene termine, live.
final pastEventsProvider = StreamProvider<List<EventModel>>(
  (ref) => ref.watch(eventRepositoryProvider).watchPastEvents(),
);

/// wer laut reihenfolge den nächsten termin ausrichtet.
/// - die startseite zeigt damit „als nächstes lädt … ein“
///
/// braucht zwei live-quellen: mitglieder und abgeschlossene termine.
/// jede davon kann gerade laden, einen fehler haben oder fertig sein.
/// daraus wird ein gemeinsamer zustand:
/// - eine quelle hat einen fehler -> fehler weitergeben
/// - eine quelle lädt noch -> „lädt“
/// - beide fertig -> gastgeber berechnen
///
/// das `!` heißt „ist hier sicher nicht null“: wer `hasError` ist, hat
/// auch einen fehler und einen stacktrace.
final nextHostProvider = Provider<AsyncValue<UserModel?>>((ref) {
  final members = ref.watch(allUsersProvider);
  final pastEvents = ref.watch(pastEventsProvider);

  if (members.hasError) {
    return AsyncError(members.error!, members.stackTrace!);
  }
  if (pastEvents.hasError) {
    return AsyncError(pastEvents.error!, pastEvents.stackTrace!);
  }
  if (!members.hasValue || !pastEvents.hasValue) return const AsyncLoading();

  return AsyncData(calculateNextHost(members.value!, pastEvents.value!));
});

