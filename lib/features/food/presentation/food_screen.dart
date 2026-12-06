import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/event_model.dart';
import '../../../core/models/food_vote_model.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/date_time_picker.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../auth/data/auth_repository.dart';
import '../../event/data/event_providers.dart';
import '../../event/presentation/event_controller_provider.dart';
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
/// - [_ChangeDeadlineButton]: der gastgeber ändert die frist
/// - [_ResultCard]: nach der frist das ergebnis
/// - [_HostChoice]: auswahl für den gastgeber bei gleichstand
/// - [_CategoryList]: alle essensrichtungen, die eigene wahl markiert
/// - [_CategoryTile]: eine zeile davon
/// - [_VoteDistribution]: zwischenstand aller stimmen als balken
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

    final isOpen = FoodVoting.isOpen(event, now);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        _DeadlineInfo(event: event, now: now),
        // nach der frist ist das ergebnis das wichtigste -> gleich oben
        if (!isOpen) ...[
          const SizedBox(height: AppSpacing.sm),
          _ResultCard(event: event),
        ],
        const SizedBox(height: AppSpacing.lg),
        _CategoryList(eventId: event.id, canVote: isOpen),
        const SizedBox(height: AppSpacing.lg),
        _VoteDistribution(eventId: event.id),
      ],
    );
  }
}

/// karte mit dem ergebnis, nur nach der frist sichtbar.
/// - ergebnis eingetragen -> „ergebnis: burger“
/// - klare mehrheit, aber noch nicht eingetragen -> trotzdem schon zeigen
///   (das eintragen erledigt `food_result_sync.dart` im hintergrund)
/// - gleichstand oder keine stimmen -> hinweis, dass der gastgeber
///   entscheidet; der gastgeber selbst sieht darunter knöpfe zum wählen
class _ResultCard extends ConsumerWidget {
  const _ResultCard({required this.event});

  final EventModel event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final votes = ref.watch(foodVotesProvider(event.id)).value ?? [];
    final leading = FoodVoting.leadingCategories(votes);

    // `??`: gespeichertes ergebnis, sonst die klare mehrheit (falls es eine
    // gibt), sonst `null`
    final result =
        event.selectedFoodCategory ??
        (leading.length == 1 ? leading.single : null);

    final String text;
    if (result != null) {
      text = 'Ergebnis: $result';
    } else if (leading.isEmpty) {
      text = 'Niemand hat gewählt. Der Gastgeber entscheidet.';
    } else {
      text = 'Gleichstand: ${leading.join(', ')}. Der Gastgeber entscheidet.';
    }

    // gastgeber entscheidet selbst, wenn es kein ergebnis gibt
    final myUid = ref.watch(authStateProvider).value?.uid;
    final hostMustChoose = result == null && myUid == event.hostId;
    // gleichstand -> nur die gleichplatzierten, keine stimmen -> alle
    final choices = leading.isEmpty ? FoodVoteModel.categories : leading;

    return Card(
      // `primaryContainer`: hervorgehobene fläche aus dem theme
      color: theme.colorScheme.primaryContainer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            leading: Icon(
              result != null ? Icons.restaurant : Icons.balance,
              color: theme.colorScheme.onPrimaryContainer,
            ),
            title: Text(
              text,
              key: const Key('foodResultText'),
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ),
          if (hostMustChoose) _HostChoice(eventId: event.id, choices: choices),
        ],
      ),
    );
  }
}

/// knöpfe für den gastgeber: er legt die essensrichtung selbst fest.
/// - nur bei gleichstand (auswahl: die gleichplatzierten) oder wenn
///   niemand gewählt hat (auswahl: alle richtungen)
/// - `StatefulWidget`, weil es sich merken muss, ob gerade gespeichert wird
///   -> solange sind die knöpfe gesperrt
class _HostChoice extends ConsumerStatefulWidget {
  const _HostChoice({required this.eventId, required this.choices});

  final String eventId;
  final List<String> choices;

  @override
  ConsumerState<_HostChoice> createState() => _HostChoiceState();
}

class _HostChoiceState extends ConsumerState<_HostChoice> {
  bool _isSaving = false;

  Future<void> _choose(String category) async {
    // den „messenger“ vor dem `await` holen, siehe `_CategoryList`
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _isSaving = true);
    try {
      // dieselbe methode wie beim automatischen eintragen
      // -> dieselben prüfungen (frist vorbei, noch kein ergebnis)
      await ref
          .read(foodVoteRepositoryProvider)
          .saveResult(eventId: widget.eventId, category: category);
    } on Exception catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Du bist Gastgeber. Bitte wähle die Richtung:'),
          const SizedBox(height: AppSpacing.sm),
          // `Wrap`: knöpfe nebeneinander, bei wenig platz in die nächste zeile
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final category in widget.choices)
                ActionChip(
                  key: Key('hostFoodChoice-$category'),
                  label: Text(category),
                  onPressed: _isSaving ? null : () => _choose(category),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// liste aller essensrichtungen, die eigene wahl ist markiert.
/// - lädt dafür die stimmen des termins (live) und sucht die eigene heraus
/// - antippen speichert die wahl; eine andere richtung antippen ändert sie
/// - nach der frist ist die liste gesperrt, die wahl bleibt sichtbar
/// - `StatefulWidget`, weil es sich merken muss, ob gerade gespeichert wird
///   -> solange sind alle zeilen gesperrt, damit nichts doppelt rausgeht
class _CategoryList extends ConsumerStatefulWidget {
  const _CategoryList({required this.eventId, required this.canVote});

  final String eventId;

  /// darf noch gewählt werden? (termin geplant und frist nicht vorbei)
  final bool canVote;

  @override
  ConsumerState<_CategoryList> createState() => _CategoryListState();
}

class _CategoryListState extends ConsumerState<_CategoryList> {
  bool _isSaving = false;

  Future<void> _vote(String category) async {
    final user = ref.read(authStateProvider).value;
    if (user == null) return;

    // den „messenger“ für hinweise vor dem `await` holen
    // -> nach dem warten ist das widget evtl. schon weg
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _isSaving = true);
    try {
      await ref
          .read(foodVoteRepositoryProvider)
          .castVote(
            eventId: widget.eventId,
            userId: user.uid,
            category: category,
          );
      messenger.showSnackBar(SnackBar(content: Text('Gewählt: $category')));
    } on Exception catch (error) {
      // z. b. frist gerade abgelaufen; der text kommt fertig aus dem
      // repository
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      // `finally` läuft immer, ob erfolg oder fehler -> zeilen wieder frei
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final votes = ref.watch(foodVotesProvider(widget.eventId));
    final myUid = ref.watch(authStateProvider).value?.uid;
    final canTap = widget.canVote && !_isSaving;

    return votes.when(
      loading: () => const LoadingIndicator(message: 'Stimmen werden geladen'),
      error: (_, _) => ErrorView(
        message: 'Stimmen konnten nicht geladen werden.',
        onRetry: () => ref.invalidate(foodVotesProvider(widget.eventId)),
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
              _CategoryTile(
                category: category,
                isMine: category == myCategory,
                // `null` = nicht antippbar, die zeile erscheint ausgegraut
                onTap: canTap ? () => _vote(category) : null,
              ),
          ],
        );
      },
    );
  }
}

/// eine zeile in der liste: name der richtung, eigene wahl mit haken.
/// - antippen wählt diese richtung (solange die abstimmung offen ist)
class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.category,
    required this.isMine,
    required this.onTap,
  });

  final String category;
  final bool isMine;

  /// was beim antippen passiert; `null` = gesperrt
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: Key('foodCategory-$category'),
      // `selected` färbt die zeile in der hauptfarbe des themes ein
      selected: isMine,
      leading: Icon(isMine ? Icons.check_circle : Icons.radio_button_unchecked),
      title: Text(category),
      enabled: onTap != null,
      onTap: onTap,
    );
  }
}

/// karte oben: bis wann kann man wählen?
/// - offen: „offen bis …“ und wie lange noch
/// - vorbei: „abstimmung beendet“
class _DeadlineInfo extends ConsumerWidget {
  const _DeadlineInfo({required this.event, required this.now});

  final EventModel event;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isOpen = FoodVoting.isOpen(event, now);
    final deadline = event.foodVotingDeadline;

    // nur der gastgeber darf die frist ändern, und nur solange das essen
    // noch nicht feststeht
    final myUid = ref.watch(authStateProvider).value?.uid;
    final canChangeDeadline =
        myUid == event.hostId &&
        event.status == EventStatus.planned &&
        event.selectedFoodCategory == null;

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            leading: Icon(
              isOpen ? Icons.how_to_vote_outlined : Icons.lock_outline,
              color: theme.colorScheme.primary,
            ),
            title: const Text('Essensabstimmung'),
            subtitle: Text(details, key: const Key('foodDeadlineText')),
          ),
          if (canChangeDeadline) _ChangeDeadlineButton(event: event),
        ],
      ),
    );
  }
}

/// knopf „frist ändern“, nur für den gastgeber.
/// - öffnet erst den kalender, dann die uhr (wie beim termin anlegen)
/// - auch nach der frist sichtbar, solange das essen nicht feststeht
///   -> z. b. hat niemand gewählt: eine neue frist öffnet die abstimmung
///      wieder
/// - geprüft wird im repository (zukunft, vor dem termin); klappt etwas
///   nicht, erscheint der fehlertext unten
class _ChangeDeadlineButton extends ConsumerWidget {
  const _ChangeDeadlineButton({required this.event});

  final EventModel event;

  Future<void> _change(BuildContext context, WidgetRef ref) async {
    final deadline = await pickDateTime(
      context,
      initial: event.foodVotingDeadline,
    );
    if (deadline == null || !context.mounted) return;

    // den „messenger“ vor dem `await` holen, siehe `_CategoryList`
    final messenger = ScaffoldMessenger.of(context);
    final controller = ref.read(eventControllerProvider.notifier);
    final ok = await controller.updateFoodVotingDeadline(event.id, deadline);
    // ist der screen inzwischen weg, nichts mehr anzeigen
    if (ok || !context.mounted) return;
    final error = ref.read(eventControllerProvider).error;
    messenger.showSnackBar(SnackBar(content: Text(error.toString())));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // solange gespeichert wird, ist der knopf gesperrt
    final isBusy = ref.watch(eventControllerProvider).isLoading;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: TextButton.icon(
        key: const Key('changeFoodDeadlineButton'),
        onPressed: isBusy ? null : () => _change(context, ref),
        icon: const Icon(Icons.edit_calendar_outlined),
        label: const Text('Frist ändern'),
      ),
    );
  }
}

/// zwischenstand: wie viele stimmen hat jede richtung?
/// - ein balken je richtung, die meisten stimmen oben
/// - alle sehen live, wohin es geht, und können ihre wahl noch anpassen
class _VoteDistribution extends ConsumerWidget {
  const _VoteDistribution({required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    // derselbe provider wie in der auswahlliste
    // -> firestore wird nur einmal abgefragt, beide widgets teilen die daten
    final votes = ref.watch(foodVotesProvider(eventId)).value;
    // lade- und fehlerzustand zeigt schon die auswahlliste darüber
    if (votes == null) return const SizedBox.shrink();

    final counts = FoodVoting.countVotes(votes);
    final totalVotes = votes.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Zwischenstand ($totalVotes '
          '${totalVotes == 1 ? 'Stimme' : 'Stimmen'})',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        if (counts.isEmpty)
          Text(
            'Noch hat niemand gewählt.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          )
        else
          for (final count in counts)
            _DistributionBar(count: count, totalVotes: totalVotes),
      ],
    );
  }
}

/// ein balken: name und anzahl darüber, darunter der anteil als balken.
class _DistributionBar extends StatelessWidget {
  const _DistributionBar({required this.count, required this.totalVotes});

  final CategoryCount count;
  final int totalVotes;

  @override
  Widget build(BuildContext context) {
    // anteil zwischen 0 und 1, z. b. 2 von 4 stimmen -> 0.5
    final share = count.votes / totalVotes;

    return Padding(
      key: Key('foodBar-${count.category}'),
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(count.category)),
              Text('${count.votes}'),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          // `LinearProgressIndicator` mit festem wert ist ein einfacher
          // balken; die farben kommen aus dem theme
          LinearProgressIndicator(value: share),
        ],
      ),
    );
  }
}
