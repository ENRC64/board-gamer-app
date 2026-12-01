import 'package:board_gamer_app/features/games/presentation/game_vote_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Riverpod-Provider, der den GameVoteController für die UI bereitstellt.
final gameVoteControllerProvider =
    AsyncNotifierProvider<GameVoteController, void>(GameVoteController.new);
