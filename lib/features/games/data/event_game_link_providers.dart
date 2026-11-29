import 'package:board_gamer_app/core/models/event_game_link_model.dart';
import 'package:board_gamer_app/core/models/game_suggestion_usage.dart';
import 'package:board_gamer_app/core/providers/firebase_providers.dart';
import 'package:board_gamer_app/features/games/data/event_game_link_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Riverpod-Provider für Zuordnungen von Spielen zu Terminen: das Repository
/// sowie die Live-Streams der Zuordnungen und des Usage-Zählers.
final eventGameLinkRepositoryProvider = Provider<EventGameLinkRepository>(
  (ref) => EventGameLinkRepository(ref.watch(firestoreProvider)),
);

/// Zuordnungen eines Termins, live.
final eventLinksProvider =
    StreamProvider.family<List<EventGameLinkModel>, String>(
      (ref, eventId) =>
          ref.watch(eventGameLinkRepositoryProvider).watchForEvent(eventId),
    );

/// Zuordnungen eines Spiels, live.
final suggestionLinksProvider =
    StreamProvider.family<List<EventGameLinkModel>, String>(
      (ref, suggestionId) => ref
          .watch(eventGameLinkRepositoryProvider)
          .watchForSuggestion(suggestionId),
    );

/// Usage-Zähler eines globalen Vorschlags, live.
final gameSuggestionUsageProvider =
    StreamProvider.family<GameSuggestionUsage, String>(
      (ref, suggestionId) =>
          ref.watch(eventGameLinkRepositoryProvider).watchUsage(suggestionId),
    );
