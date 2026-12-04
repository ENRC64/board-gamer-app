import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_repository.dart';
import '../../event/data/event_failure.dart';
import '../data/game_vote_providers.dart';

/// Schreibaktionen für Spielstimmen (abgeben, zurücknehmen) des angemeldeten
/// Users; der Zustand dient der UI als Lade-/Fehleranzeige.
class GameVoteController extends AsyncNotifier<void> {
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

  Future<bool> submit(
    String eventId,
    Map<String, bool> choices,
    DateTime now,
  ) => _run(
    (uid) => ref
        .read(gameVoteRepositoryProvider)
        .submit(eventId: eventId, userId: uid, choices: choices, now: now),
  );

  Future<bool> reset(String eventId, DateTime now) => _run(
    (uid) => ref
        .read(gameVoteRepositoryProvider)
        .reset(eventId: eventId, userId: uid, now: now),
  );
}
