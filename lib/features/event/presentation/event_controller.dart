import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/event_model.dart';
import '../../auth/data/auth_repository.dart';
import '../data/event_failure.dart';
import '../data/event_providers.dart';
import '../data/event_repository.dart';

/// (Enrico) führt aus, was nutzer auf der startseite mit dem termin machen:
/// anlegen, verschieben, starten, beenden, absagen.
/// - der screen sagt nur „termin starten“, alles weitere passiert hier
/// - solange eine aktion läuft, sind die knöpfe gesperrt
///   -> niemand legt aus versehen durch doppeltes tippen zwei termine an
/// - geht etwas schief, zeigt der screen den fehlertext unten an
///
/// technisch:
/// - controller = vermittler zwischen screen und repository
///   -> der screen kennt das repository nicht, das repository kennt den
///      screen nicht
/// - `AsyncNotifier<void>`: ein riverpod-baustein, der einen zustand hält
///   und änderungen an alle beobachter meldet
///   - `void`: es gibt kein ergebnis zum anzeigen, nur den zustand der
///     letzten aktion
///   - mögliche zustände: lädt (`AsyncLoading`), fehler (`AsyncError`),
///     fertig (`AsyncData`)
class EventController extends AsyncNotifier<void> {
  /// startzustand: nichts zu tun, also sofort „fertig“
  @override
  Future<void> build() async {}

  EventRepository get _repository => ref.read(eventRepositoryProvider);

  /// uid des angemeldeten nutzers
  /// - das repository braucht sie, um zu prüfen, ob er gastgeber ist
  /// - ist niemand angemeldet (z. b. sitzung abgelaufen), gibt es einen
  ///   fehler mit hinweis statt eines absturzes
  String get _currentUserId {
    final user = ref.read(authStateProvider).value;
    if (user == null) throw const EventFailure('Bitte erneut anmelden.');
    return user.uid;
  }

  // ---------------------------------------------------------------------------
  // aktionen für den screen
  // alle geben `true` zurück, wenn es geklappt hat, sonst `false`
  // ---------------------------------------------------------------------------

  Future<bool> create(DateTime date) {
    return _runAction(
      () => _repository.createNextEvent(
        currentUserId: _currentUserId,
        date: date,
      ),
    );
  }

  Future<bool> reschedule(String eventId, DateTime date) {
    return _runAction(
      () => _repository.updateDate(
        eventId: eventId,
        date: date,
        currentUserId: _currentUserId,
      ),
    );
  }

  Future<bool> start(String eventId) =>
      _changeStatus(eventId, EventStatus.active);

  Future<bool> finish(String eventId) =>
      _changeStatus(eventId, EventStatus.completed);

  Future<bool> cancel(String eventId) => _runAction(
    () => _repository.cancelEvent(
      eventId: eventId,
      currentUserId: _currentUserId,
    ),
  );

  Future<bool> updateVotingDeadline(String eventId, DateTime? deadline) =>
      _runAction(
        () => _repository.updateVotingDeadline(
          eventId: eventId,
          deadline: deadline,
          currentUserId: _currentUserId,
        ),
      );

  Future<bool> updateFoodVotingDeadline(String eventId, DateTime deadline) =>
      _runAction(
        () => _repository.updateFoodVotingDeadline(
          eventId: eventId,
          deadline: deadline,
          currentUserId: _currentUserId,
        ),
      );

  Future<bool> _changeStatus(String eventId, EventStatus next) => _runAction(
    () => _repository.updateStatus(
      eventId: eventId,
      next: next,
      currentUserId: _currentUserId,
    ),
  );

  Future<bool> _runAction(Future<void> Function() action) async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(action);
    if (ref.mounted) state = result;
    return !result.hasError;
  }
}
