import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/event_model.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../event/domain/event_utils.dart';
import '../data/event_game_link_providers.dart';
import '../data/game_suggestion_providers.dart';
import '../domain/game_suggestion_rules.dart';

/// Abschnitt im Termin-Bildschirm: die diesem Termin zugeordneten Spiele
/// (Titel, Spielerzahl, Beschreibung) mit Lade-, Fehler- und Leerzustand.
class EventGamesSection extends ConsumerWidget {
  const EventGamesSection({super.key, required this.event, required this.now});

  final EventModel event;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final links = ref.watch(eventLinksProvider(event.id));
    final suggestions = ref.watch(gameSuggestionsProvider);
    final theme = Theme.of(context);

    Widget body;
    if (links.hasError || suggestions.hasError) {
      body = ErrorView(
        message: 'Die Spiele dieses Termins konnten nicht geladen werden.',
        onRetry: () {
          ref.invalidate(eventLinksProvider(event.id));
          ref.invalidate(gameSuggestionsProvider);
        },
      );
    } else if (!links.hasValue || !suggestions.hasValue) {
      body = const LoadingIndicator(message: 'Lade Spiele …');
    } else {
      final linked = {for (final l in links.requireValue) l.suggestionId};
      final games = suggestions.requireValue
          .where((s) => linked.contains(s.id))
          .toList();
      body = games.isEmpty
          ? Text(
              'Noch keine Spiele für diesen Termin vorgeschlagen.',
              key: const Key('eventGamesEmpty'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          : Column(
              children: [
                for (final game in games)
                  ListTile(
                    key: Key('eventGame-${game.id}'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.extension_outlined),
                    title: Text(game.title),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          playerCountLabel(game.minPlayers, game.maxPlayers),
                        ),
                        if (game.description.isNotEmpty) Text(game.description),
                      ],
                    ),
                  ),
              ],
            );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Vorgeschlagene Spiele', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        Text(
          votingTitle(event, now),
          key: const Key('eventGamesVotingStatus'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        body,
      ],
    );
  }
}
