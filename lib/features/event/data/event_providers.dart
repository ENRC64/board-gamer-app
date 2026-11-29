import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/event_model.dart';
import '../../../core/models/user_model.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../profile/data/user_repository.dart';
import '../domain/host_rotation.dart';
import 'event_repository.dart';

/// Provider für Terminzugriff und die zugehörigen Live-Daten.
final eventRepositoryProvider = Provider<EventRepository>(
  (ref) => EventRepository(ref.watch(firestoreProvider)),
);

/// Der nächste Termin, live.
final nextEventProvider = StreamProvider<EventModel?>(
  (ref) => ref.watch(eventRepositoryProvider).watchNextEvent(),
);

/// Abgeschlossene Termine, live.
final pastEventsProvider = StreamProvider<List<EventModel>>(
  (ref) => ref.watch(eventRepositoryProvider).watchPastEvents(),
);

/// Geplante Termine, live, nach Datum sortiert.
final plannedEventsProvider = StreamProvider<List<EventModel>>(
  (ref) => ref.watch(eventRepositoryProvider).watchPlannedEvents(),
);

/// Wer laut Rotation den nächsten Termin ausrichtet (A-05).
final nextHostProvider = Provider<AsyncValue<UserModel?>>((ref) {
  final users = ref.watch(allUsersProvider);
  final past = ref.watch(pastEventsProvider);
  if (users.hasError) return AsyncError(users.error!, users.stackTrace!);
  if (past.hasError) return AsyncError(past.error!, past.stackTrace!);
  if (!users.hasValue || !past.hasValue) return const AsyncLoading();
  return AsyncData(calculateNextHost(users.value!, past.value!));
});
