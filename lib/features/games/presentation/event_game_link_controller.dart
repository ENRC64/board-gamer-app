import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_repository.dart';
import '../../event/data/event_failure.dart';
import '../data/event_game_link_repository.dart';

/// Schreibaktionen für Zuordnungen Spiel ↔ Termin (zuordnen, entfernen) für
/// den angemeldeten User; der Zustand dient der UI als Lade-/Fehleranzeige.
class EventGameLinkController extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  Future<bool> _run(Future<void> Function(String uid) operation) async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      final uid = ref.read(authStateProvider).value?.uid;
      if (uid == null) {
        throw const EventFailure('Bitte melde dich erneut an.');
      }
      await operation(uid);
    });
    if (!ref.mounted) return false;
    state = result;
    return !result.hasError;
  }

  Future<bool> link(String eventId, String suggestionId) => _run(
    (uid) => ref
        .read(eventGameLinkRepositoryProvider)
        .link(eventId: eventId, suggestionId: suggestionId, userId: uid),
  );

  Future<bool> unlink(String eventId, String suggestionId) => _run(
    (uid) => ref
        .read(eventGameLinkRepositoryProvider)
        .unlink(eventId: eventId, suggestionId: suggestionId, userId: uid),
  );
}

final eventGameLinkControllerProvider =
    AsyncNotifierProvider<EventGameLinkController, void>(
      EventGameLinkController.new,
    );
