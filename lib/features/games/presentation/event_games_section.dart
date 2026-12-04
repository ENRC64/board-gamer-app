import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/event_model.dart';
import '../../../core/models/game_vote_model.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../auth/data/auth_repository.dart';
import '../../event/data/event_failure.dart';
import '../../event/domain/event_utils.dart';
import '../data/event_game_link_providers.dart';
import '../data/game_suggestion_providers.dart';
import '../data/game_vote_providers.dart';
import '../domain/game_suggestion_rules.dart';
import '../domain/game_vote_results.dart';
import 'game_vote_controller_provider.dart';

/// Abschnitt im Termin-Bildschirm: die diesem Termin zugeordneten Spiele
/// (Titel, Spielerzahl, Beschreibung) mit Lade-, Fehler- und Leerzustand
/// sowie der Abstimmung (Chips, Abgeben, Zurücksetzen, Zwischenstand).
class EventGamesSection extends ConsumerStatefulWidget {
  const EventGamesSection({super.key, required this.event, required this.now});

  final EventModel event;
  final DateTime now;

  @override
  ConsumerState<EventGamesSection> createState() => _EventGamesSectionState();
}

class _EventGamesSectionState extends ConsumerState<EventGamesSection> {
  // Lokale Auswahl (Zustimmungen); wird erst durch „Voting abgeben“ gespeichert.
  final Set<String> _approved = {};

  EventModel get event => widget.event;

  void _showError(String fallback) {
    final error = ref.read(gameVoteControllerProvider).error;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error is EventFailure ? error.message : fallback)),
    );
  }

  Future<void> _submit(List<String> gameIds) async {
    final choices = {for (final id in gameIds) id: _approved.contains(id)};
    final ok = await ref
        .read(gameVoteControllerProvider.notifier)
        .submit(event.id, choices, widget.now);
    if (!mounted || ok) return;
    _showError('Die Stimmen konnten nicht gespeichert werden.');
  }

  Future<void> _reset() async {
    final ok = await ref
        .read(gameVoteControllerProvider.notifier)
        .reset(event.id, widget.now);
    if (!mounted || ok) return;
    _showError('Die Stimmen konnten nicht zurückgenommen werden.');
  }

  void _showResults(List<GameVoteResult> results, bool open) {
    final title = open ? 'Zwischenstand' : 'Ergebnis';
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          title,
          key: const Key('gameVoteResultsTitle'),
          textAlign: TextAlign.center,
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: AppSpacing.sm),
              Divider(color: Theme.of(context).dividerColor),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (var index = 0; index < results.length; index++)
                      ListTile(
                        key: Key(
                          'gameVoteResult-${results[index].suggestionId}',
                        ),
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          results[index].title,
                          key: Key(
                            'gameVoteResultTitle-${results[index].suggestionId}',
                          ),
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        trailing: Text(
                          '${results[index].votes}',
                          key: Key(
                            'gameVoteCount-${results[index].suggestionId}',
                          ),
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        leading: Text(
                          '${index + 1}.',
                          key: Key(
                            'gameVoteRank-${results[index].suggestionId}',
                          ),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Schließen'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final links = ref.watch(eventLinksProvider(event.id));
    final suggestions = ref.watch(gameSuggestionsProvider);
    final votes = ref.watch(eventGameVotesProvider(event.id));
    final uid = ref.watch(authStateProvider).value?.uid;
    final busy = ref.watch(gameVoteControllerProvider).isLoading;
    final theme = Theme.of(context);

    Widget body;
    if (links.hasError || suggestions.hasError || votes.hasError) {
      body = ErrorView(
        message: 'Die Spiele dieses Termins konnten nicht geladen werden.',
        onRetry: () {
          ref.invalidate(eventLinksProvider(event.id));
          ref.invalidate(gameSuggestionsProvider);
          ref.invalidate(eventGameVotesProvider(event.id));
        },
      );
    } else if (!links.hasValue || !suggestions.hasValue || !votes.hasValue) {
      body = const LoadingIndicator(message: 'Lade Spiele …');
    } else {
      final linked = {for (final l in links.requireValue) l.suggestionId};
      final games = suggestions.requireValue
          .where((s) => linked.contains(s.id))
          .toList();
      if (games.isEmpty) {
        body = Text(
          'Noch keine Spiele für diesen Termin vorgeschlagen.',
          key: const Key('eventGamesEmpty'),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        );
      } else {
        final gameIds = [for (final g in games) g.id];
        final allVotes = votes.requireValue;
        final ownVotes = <String, GameVoteModel>{
          for (final v in allVotes)
            if (v.userId == uid) v.suggestionId: v,
        };
        final submitted = gameIds.any(ownVotes.containsKey);
        final open = isVotingOpen(event, widget.now);
        final canEdit = open && !submitted && !busy && uid != null;
        final results = rankGameVotes(
          titlesById: {for (final g in games) g.id: g.title},
          votes: allVotes,
        );

        body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final game in games)
              Padding(
                key: Key('eventGame-${game.id}'),
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Icon(Icons.extension_outlined),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(game.title, style: theme.textTheme.bodyLarge),
                          Text(
                            playerCountLabel(game.minPlayers, game.maxPlayers),
                            style: theme.textTheme.bodyMedium,
                          ),
                          if (game.description.isNotEmpty)
                            Text(game.description),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    // Feste Breite, passend für „✔ Nice“.
                    SizedBox(
                      width: 104,
                      child: FilterChip(
                        key: Key('voteChip-${game.id}'),
                        label: const Text('Nice'),
                        showCheckmark: true,
                        selected: submitted
                            ? (ownVotes[game.id]?.approve ?? false)
                            : _approved.contains(game.id),
                        onSelected: canEdit
                            ? (value) => setState(() {
                                value
                                    ? _approved.add(game.id)
                                    : _approved.remove(game.id);
                              })
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            if (submitted)
              OutlinedButton(
                key: const Key('resetVotingButton'),
                onPressed: open && !busy ? _reset : null,
                child: const Text('Reset Voting'),
              )
            else
              FilledButton(
                key: const Key('submitVotingButton'),
                onPressed: canEdit ? () => _submit(gameIds) : null,
                child: const Text('Voting abgeben'),
              ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton(
              key: const Key('votingResultsButton'),
              onPressed: () => _showResults(results, open),
              child: Text(open ? 'Zwischenstand' : 'Ergebnis'),
            ),
          ],
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Vorgeschlagene Spiele', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        Text(
          votingTitle(event, widget.now),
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
