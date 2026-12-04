import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_failure.dart';
import '../data/auth_repository.dart';

/// (Enrico) führt aus, was nutzer auf dem login-screen und im profil tun:
/// anmelden, registrieren, abmelden.
/// - solange eine aktion läuft, zeigt der anmelde-knopf einen ladekreis und
///   ist gesperrt -> kein doppeltes absenden
/// - geht etwas schief, steht der fehlertext unter dem formular
///
/// technisch:
/// - controller = vermittler zwischen screen und repository
/// - `AsyncNotifier<void>`: hält den zustand der letzten aktion
///   - lädt (`AsyncLoading`), fehler (`AsyncError` mit einer
///     [AuthFailure]), fertig (`AsyncData`)
///   - `void`: es gibt kein ergebnis zum anzeigen
/// - nach erfolgreicher anmeldung muss hier nichts weiter passieren: der
///   router merkt die anmeldung selbst und wechselt zur startseite
class AuthController extends AsyncNotifier<void> {
  /// startzustand: nichts zu tun, also sofort „fertig“
  @override
  Future<void> build() async {}

  AuthRepository get _repository => ref.read(authRepositoryProvider);

  // alle aktionen geben `true` zurück, wenn es geklappt hat, sonst `false`

  Future<bool> signIn({required String email, required String password}) {
    return _runAction(
      () => _repository.signIn(email: email, password: password),
    );
  }

  Future<bool> signUp({
    required String email,
    required String password,
    required String displayName,
  }) {
    return _runAction(
      () => _repository.signUp(
        email: email,
        password: password,
        displayName: displayName,
      ),
    );
  }

  Future<bool> signOut() => _runAction(_repository.signOut);

  /// führt [action] aus und hält den zustand dabei aktuell.
  /// 1. zustand auf „lädt“ -> der screen sperrt den knopf
  /// 2. aktion ausführen; `AsyncValue.guard` fängt jeden fehler ab und
  ///    macht daraus einen fehler-zustand -> kein absturz
  /// 3. ergebnis als neuen zustand setzen
  ///    - `ref.mounted`: ist der controller inzwischen weg (z. b. weil der
  ///      screen nach dem anmelden verschwunden ist), nichts mehr setzen
  ///
  /// gleich aufgebaut wie im `EventController`.
  Future<bool> _runAction(Future<void> Function() action) async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(action);
    if (ref.mounted) state = result;
    return !result.hasError;
  }
}

final authControllerProvider = AsyncNotifierProvider<AuthController, void>(
  AuthController.new,
);
