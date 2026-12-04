import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/event_model.dart';
import '../../auth/data/auth_repository.dart';
import '../data/event_failure.dart';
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

  Future<bool> cancel(String eventId) {
    return _runAction(
      () => _repository.deleteEvent(
        eventId: eventId,
        currentUserId: _currentUserId,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // hilfsfunktionen
  // ---------------------------------------------------------------------------

  Future<bool> _changeStatus(String eventId, EventStatus next) {
    return _runAction(
      () => _repository.updateStatus(
        eventId: eventId,
        next: next,
        currentUserId: _currentUserId,
      ),
    );
  }

  /// führt [action] aus und hält den zustand dabei aktuell.
  /// 1. zustand auf „lädt“ -> der screen sperrt die knöpfe
  /// 2. aktion ausführen
  ///    - `AsyncValue.guard` fängt jeden fehler ab und macht daraus einen
  ///      fehler-zustand -> kein `try`/`catch` nötig, kein absturz
  ///    - auch der fehler aus [_currentUserId] landet hier, weil die uid erst
  ///      innerhalb der aktion gelesen wird
  /// 3. ergebnis als neuen zustand setzen -> „fertig“ oder „fehler“
  ///    - `ref.mounted`: ist der controller inzwischen weg (z. b. abgemeldet),
  ///      darf er keinen zustand mehr setzen
  Future<bool> _runAction(Future<void> Function() action) async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(action);
    if (ref.mounted) state = result;
    return !result.hasError;
  }
}

final eventControllerProvider = AsyncNotifierProvider<EventController, void>(
  EventController.new,
);
