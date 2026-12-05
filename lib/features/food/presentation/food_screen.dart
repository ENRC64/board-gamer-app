import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/event_model.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../event/data/event_providers.dart';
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

/// es gibt einen termin: frist anzeigen (auswahl folgt darunter).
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
      children: [_DeadlineInfo(event: event, now: now)],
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
