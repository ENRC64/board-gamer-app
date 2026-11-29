import 'package:board_gamer_app/features/games/presentation/event_game_link_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Riverpod-Provider, der den EventGameLinkController für die UI bereitstellt.
final eventGameLinkControllerProvider =
    AsyncNotifierProvider<EventGameLinkController, void>(
      EventGameLinkController.new,
    );
