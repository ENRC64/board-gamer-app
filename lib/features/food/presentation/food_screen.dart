import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/event_model.dart';
import '../../../core/models/food_vote_model.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../auth/data/auth_repository.dart';
import '../../event/data/event_providers.dart';
import '../data/food_vote_repository.dart';
import '../domain/food_voting.dart';

/// (Enrico) bereich „essen“ in der leiste unten: die essensabstimmung.
/// - vor jedem spieleabend wählt jedes mitglied seine lieblingsrichtung
/// - oben steht, bis wann man wählen kann
/// - gibt es keinen termin, gibt es auch nichts abzustimmen
///
/// technisch, aufgeteilt in kleine widgets:
/// - [FoodScreen]: lädt den nächsten termin und entscheidet, was erscheint
/// - [_FoodVotingView]: es gibt einen termin
/// - [_DeadlineInfo]: frist und ob noch gewählt werden kann
/// - [_CategoryList]: alle essensrichtungen, die eigene wahl markiert
/// - [_CategoryTile]: eine zeile davon
class FoodScreen extends ConsumerWidget {
  const FoodScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nextEvent = ref.watch(nextEventProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Essen')),
      // `when` behandelt die drei möglichen zustände beim laden
      body: nextEvent.when(
        loading: () => const LoadingIndicator(message: 'Termin wird geladen'),
        error: (_, _) => ErrorView(
          message: 'Termin konnte nicht geladen werden.',
          onRetry: () => ref.invalidate(nextEventProvider),
        ),
        data: (event) => event == null
            ? const EmptyState(
                icon: Icons.restaurant_outlined,
                title: 'Noch kein Termin',
                message:
                    'Sobald der nächste Spieleabend feststeht, könnt ihr '
                    'hier die Essensrichtung wählen.',
              )
            : _FoodVotingView(event: event),
      ),
    );
  }
}

/// es gibt einen termin: oben die frist, darunter die essensrichtungen.
class _FoodVotingView extends ConsumerWidget {
  const _FoodVotingView({required this.event});

  final EventModel event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // aktuelle uhrzeit, tickt alle 30 sekunden weiter
    // -> „noch 3 stunden“ zählt mit, und nach der frist springt die
    //    anzeige von selbst auf „beendet“
    final now = ref.watch(clockProvider).value ?? DateTime.now();

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        _DeadlineInfo(event: event, now: now),
        const SizedBox(height: AppSpacing.lg),
        _CategoryList(eventId: event.id),
      ],
    );
  }
}

/// liste aller essensrichtungen, die eigene wahl ist markiert.
/// - lädt dafür die stimmen des termins (live) und sucht die eigene heraus
class _CategoryList extends ConsumerWidget {
  const _CategoryList({required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final votes = ref.watch(foodVotesProvider(eventId));
    final myUid = ref.watch(authStateProvider).value?.uid;

    return votes.when(
      loading: () => const LoadingIndicator(message: 'Stimmen werden geladen'),
      error: (_, _) => ErrorView(
        message: 'Stimmen konnten nicht geladen werden.',
        onRetry: () => ref.invalidate(foodVotesProvider(eventId)),
      ),
      data: (allVotes) {
        // eigene stimme suchen; noch nicht gewählt -> `null`
        String? myCategory;
        for (final vote in allVotes) {
          if (vote.userId == myUid) myCategory = vote.category;
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Deine Lieblingsrichtung',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final category in FoodVoteModel.categories)
              _CategoryTile(category: category, isMine: category == myCategory),
          ],
        );
      },
    );
  }
}

/// eine zeile in der liste: name der richtung, eigene wahl mit haken.
class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.isMine});

  final String category;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: Key('foodCategory-$category'),
      // `selected` färbt die zeile in der hauptfarbe des themes ein
      selected: isMine,
      leading: Icon(isMine ? Icons.check_circle : Icons.radio_button_unchecked),
      title: Text(category),
    );
  }
}

/// karte oben: bis wann kann man wählen?
/// - offen: „offen bis …“ und wie lange noch
/// - vorbei: „abstimmung beendet“
class _DeadlineInfo extends StatelessWidget {
  const _DeadlineInfo({required this.event, required this.now});

  final EventModel event;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isOpen = FoodVoting.isOpen(event, now);
    final deadline = event.foodVotingDeadline;

    // text unter der überschrift, je nach lage
    // - beendet: frist trotzdem nennen, damit man sieht, wann schluss war
    final String details;
    if (!isOpen && deadline != null) {
      details =
          'Die Abstimmung ist beendet '
          '(Frist: ${AppDate.short(deadline)} Uhr).';
    } else if (!isOpen) {
      details = 'Die Abstimmung ist beendet.';
    } else if (deadline == null) {
      details = 'Offen, bis der Abend beginnt.';
    } else {
      details =
          'Offen bis ${AppDate.short(deadline)} Uhr '
          '(${AppDate.countdown(deadline, now)}).';
    }

    return Card(
      child: ListTile(
        leading: Icon(
          isOpen ? Icons.how_to_vote_outlined : Icons.lock_outline,
          color: theme.colorScheme.primary,
        ),
        title: const Text('Essensabstimmung'),
        subtitle: Text(details, key: const Key('foodDeadlineText')),
      ),
    );
  }
}
