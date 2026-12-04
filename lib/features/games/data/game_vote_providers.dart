import 'package:board_gamer_app/core/models/game_vote_model.dart';
import 'package:board_gamer_app/core/providers/firebase_providers.dart';
import 'package:board_gamer_app/features/games/data/game_vote_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Riverpod-Provider für Spielstimmen: Repository und Live-Stream je Termin.
final gameVoteRepositoryProvider = Provider<GameVoteRepository>(
  (ref) => GameVoteRepository(ref.watch(firestoreProvider)),
);

/// Alle Stimmen eines Termins, live.
final eventGameVotesProvider =
    StreamProvider.family<List<GameVoteModel>, String>(
      (ref, eventId) =>
          ref.watch(gameVoteRepositoryProvider).watchForEvent(eventId),
    );
