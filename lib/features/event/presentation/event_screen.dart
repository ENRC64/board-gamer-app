import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/event_model.dart';
import '../../../core/models/user_model.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/date_time_picker.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../auth/data/auth_repository.dart';
import '../../games/data/event_game_link_providers.dart';
import '../../games/presentation/event_games_section.dart';
import '../../profile/data/user_repository.dart';
import '../../status/presentation/status_section.dart';
import '../domain/event_utils.dart';
import '../data/event_providers.dart';
import 'event_card.dart';
import 'event_controller_provider.dart';

/// (Enrico) startseite der app: der nächste spieleabend.
/// - gibt es einen termin: karte mit allen infos, knöpfe für den gastgeber
///   und darunter der quick-status
/// - gibt es keinen: wer als nächstes einlädt; ist man das selbst, kann man
///   hier den termin ansetzen
///
/// technisch:
/// - die seite ist in kleine widgets aufgeteilt, jedes für einen fall:
///   - [EventScreen]: lädt den termin und entscheidet, was angezeigt wird
///   - [_EventView]: es gibt einen termin
///   - [_HostActions]: knöpfe nur für den gastgeber
///   - [_NoEventView]: es gibt keinen termin
/// - `ConsumerWidget` = widget, das riverpod-provider lesen kann (`ref`)
/// - die aktionen selbst (anlegen, starten …) macht der [EventController]
class EventScreen extends ConsumerWidget {
  const EventScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // schlägt eine aktion fehl, unten einen hinweis mit dem fehlertext zeigen
    // - `ref.listen` reagiert auf änderungen, ohne die seite neu zu zeichnen
    //   -> passend für einmalige reaktionen wie einen hinweis
    ref.listen(eventControllerProvider, (_, actionState) {
      final failed = actionState.hasError && !actionState.isLoading;
      if (failed) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(actionState.error.toString())));
      }
    });

    final nextEvent = ref.watch(nextEventProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Nächster Termin')),
      // `when` behandelt die drei möglichen zustände beim laden
      // - `(_, _)`: fehler und stacktrace werden hier nicht gebraucht
      body: nextEvent.when(
        loading: () => const LoadingIndicator(message: 'Termin wird geladen'),
        error: (_, _) => ErrorView(
          message: 'Termin konnte nicht geladen werden.',
          onRetry: () => ref.invalidate(nextEventProvider),
        ),
        data: (event) =>
            event == null ? const _NoEventView() : _EventView(event: event),
      ),
    );
  }
}

/// es gibt einen termin: karte, gastgeber-knöpfe, quick-status.
class _EventView extends ConsumerWidget {
  const _EventView({required this.event});

  final EventModel event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myUid = ref.watch(authStateProvider).value?.uid;
    // aktuelle uhrzeit für den countdown, tickt alle 30 sekunden weiter
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final isHost = myUid == event.hostId;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        EventCard(event: event, now: now, isHost: isHost),
        if (isHost) ...[
          const SizedBox(height: AppSpacing.md),
          _HostActions(event: event),
          const SizedBox(height: AppSpacing.md),
          _VotingHostSection(event: event, now: now),
        ],
        const SizedBox(height: AppSpacing.lg),
        EventGamesSection(event: event, now: now),
        const SizedBox(height: AppSpacing.lg),
        StatusSection(event: event),
      ],
    );
  }
}

/// Frist der Spieleabstimmung; nur für den Gastgeber sichtbar.
class _VotingHostSection extends ConsumerWidget {
  const _VotingHostSection({required this.event, required this.now});

  final EventModel event;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(eventControllerProvider.notifier);
    final busy = ref.watch(eventControllerProvider).isLoading;
    final eventLinks = ref.watch(eventLinksProvider(event.id));
    final isOpen = isVotingOpen(event, now);
    final title = votingTitle(event, now);

    final border = Border(
      top: BorderSide(color: Theme.of(context).dividerColor),
      bottom: BorderSide(color: Theme.of(context).dividerColor),
    );

    return ExpansionTile(
      shape: border,
      collapsedShape: border,
      key: const Key('votingHostPanel'),
      title: Text(title, key: const Key('votingTitle')),
      childrenPadding: const EdgeInsets.all(AppSpacing.md),
      children: [
        if (eventLinks.asData?.value.isEmpty == true)
          const Text(
            'Noch keine Spiele für den Termin vorgeschlagen.',
            key: Key('votingGamesEmpty'),
          ),
        OutlinedButton.icon(
          key: const Key('setVotingDeadlineButton'),
          onPressed: busy
              ? null
              : () async {
                  final deadline = await pickDateTime(
                    context,
                    initial: event.votingDeadline,
                  );
                  if (deadline != null) {
                    await controller.updateVotingDeadline(event.id, deadline);
                  }
                },
          icon: const Icon(Icons.edit_calendar_outlined),
          label: const Text('Abstimmungsende festlegen'),
        ),
        if (isOpen && event.status == EventStatus.planned) ...[
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            key: const Key('closeVotingButton'),
            onPressed: busy
                ? null
                : () => controller.updateVotingDeadline(event.id, now),
            icon: const Icon(Icons.lock_outline),
            label: const Text('Voting jetzt schließen'),
          ),
        ],
        if (event.status == EventStatus.planned &&
            event.votingDeadline != null) ...[
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            key: const Key('clearVotingDeadlineButton'),
            onPressed: busy
                ? null
                : () => controller.updateVotingDeadline(event.id, null),
            icon: const Icon(Icons.lock_open_outlined),
            label: const Text('Voting-Frist aufheben'),
          ),
        ],
      ],
    );
  }
}

/// Frist der Spieleabstimmung; nur für den Gastgeber sichtbar.
class _VotingHostSection extends ConsumerWidget {
  const _VotingHostSection({required this.event, required this.now});

  final EventModel event;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(eventControllerProvider.notifier);
    final busy = ref.watch(eventControllerProvider).isLoading;
    final eventLinks = ref.watch(eventLinksProvider(event.id));
    final isOpen = isVotingOpen(event, now);
    final title = votingTitle(event, now);

    final border = Border(
      top: BorderSide(color: Theme.of(context).dividerColor),
      bottom: BorderSide(color: Theme.of(context).dividerColor),
    );

    return ExpansionTile(
      shape: border,
      collapsedShape: border,
      key: const Key('votingHostPanel'),
      title: Text(title, key: const Key('votingTitle')),
      childrenPadding: const EdgeInsets.all(AppSpacing.md),
      children: [
        if (eventLinks.asData?.value.isEmpty == true)
          const Text(
            'Noch keine Spiele für den Termin vorgeschlagen.',
            key: Key('votingGamesEmpty'),
          ),
        OutlinedButton.icon(
          key: const Key('setVotingDeadlineButton'),
          onPressed: busy
              ? null
              : () async {
                  final deadline = await pickDateTime(
                    context,
                    initial: event.votingDeadline,
                  );
                  if (deadline != null) {
                    await controller.updateVotingDeadline(event.id, deadline);
                  }
                },
          icon: const Icon(Icons.edit_calendar_outlined),
          label: const Text('Abstimmungsende festlegen'),
        ),
        if (isOpen && event.status == EventStatus.planned) ...[
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            key: const Key('closeVotingButton'),
            onPressed: busy
                ? null
                : () => controller.updateVotingDeadline(event.id, now),
            icon: const Icon(Icons.lock_outline),
            label: const Text('Voting jetzt schließen'),
          ),
        ],
        if (event.status == EventStatus.planned &&
            event.votingDeadline != null) ...[
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            key: const Key('clearVotingDeadlineButton'),
            onPressed: busy
                ? null
                : () => controller.updateVotingDeadline(event.id, null),
            icon: const Icon(Icons.lock_open_outlined),
            label: const Text('Voting-Frist aufheben'),
          ),
        ],
      ],
    );
  }
}

/// knöpfe, die nur der gastgeber sieht.
/// - er leitet den abend, darum darf nur er starten, beenden, verschieben
///   und absagen
/// - abend geplant: starten, datum ändern, absagen
/// - abend läuft: nur noch beenden
/// - alles, was sich nicht rückgängig machen lässt, wird vorher in einem
///   dialog bestätigt -> schützt vor versehentlichem tippen
class _HostActions extends ConsumerWidget {
  const _HostActions({required this.event});

  final EventModel event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(eventControllerProvider.notifier);
    final isBusy = ref.watch(eventControllerProvider).isLoading;
    final scheme = Theme.of(context).colorScheme;

    // während eine aktion läuft, sind alle knöpfe gesperrt
    // - ein knopf mit `onPressed: null` ist in flutter automatisch grau
    //   und reagiert nicht
    VoidCallback? unlessBusy(VoidCallback onPressed) =>
        isBusy ? null : onPressed;

    if (event.status == EventStatus.active) {
      return FilledButton.icon(
        key: const Key('finishButton'),
        onPressed: unlessBusy(
          () => _confirmThen(
            context,
            title: 'Abend beenden?',
            message:
                'Danach können alle den Abend bewerten. '
                'Das lässt sich nicht rückgängig machen.',
            confirmLabel: 'Beenden',
            action: () => controller.finish(event.id),
          ),
        ),
        icon: const Icon(Icons.stop_circle_outlined),
        label: const Text('Abend beenden'),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          key: const Key('startButton'),
          onPressed: unlessBusy(
            () => _confirmThen(
              context,
              title: 'Abend starten?',
              message:
                  'Die Spieleabstimmung endet damit. '
                  'Das lässt sich nicht rückgängig machen.',
              confirmLabel: 'Starten',
              action: () => controller.start(event.id),
            ),
          ),
          icon: const Icon(Icons.play_arrow),
          label: const Text('Abend starten'),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          key: const Key('rescheduleButton'),
          onPressed: unlessBusy(() => _pickNewDate(context, controller)),
          icon: const Icon(Icons.edit_calendar_outlined),
          label: const Text('Datum ändern'),
        ),
        TextButton.icon(
          key: const Key('cancelButton'),
          // rot, weil absagen für alle folgen hat
          style: TextButton.styleFrom(foregroundColor: scheme.error),
          onPressed: busy
              ? null
              : () async {
                  final ok = await confirm(
                    context,
                    title: 'Termin absagen?',
                    message:
                        'Der Termin wird abgesagt. Zuordnungen bleiben '
                        'als Historie erhalten.',
                    confirmLabel: 'Absagen',
                    destructive: true,
                  );
                  if (ok) await controller.cancel(event.id);
                },
          icon: const Icon(Icons.event_busy_outlined),
          label: const Text('Termin absagen'),
        ),
      ],
    );
  }

  /// fragt erst in einem dialog nach und führt [action] nur bei „ja“ aus.
  /// - [destructive]: bestätigungsknopf in rot (z. b. beim absagen)
  Future<void> _confirmThen(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    bool destructive = false,
    required Future<bool> Function() action,
  }) async {
    final confirmed = await confirm(
      context,
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      destructive: destructive,
    );
    if (confirmed) await action();
  }

  /// lässt ein neues datum wählen und verschiebt den termin dorthin.
  /// - kein extra-dialog: wer abbricht, ändert nichts
  Future<void> _pickNewDate(
    BuildContext context,
    EventController controller,
  ) async {
    final newDate = await pickDateTime(context, initial: event.date);
    if (newDate != null) await controller.reschedule(event.id, newDate);
  }
}

/// es gibt keinen termin: wer ist als nächstes gastgeber?
class _NoEventView extends ConsumerWidget {
  const _NoEventView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myUid = ref.watch(authStateProvider).value?.uid;
    final nextHost = ref.watch(nextHostProvider);

    return nextHost.when(
      loading: () => const LoadingIndicator(),
      error: (_, _) => ErrorView(
        message: 'Gastgeber konnte nicht bestimmt werden.',
        // „erneut versuchen“ muss die beiden quellen neu laden, aus denen
        // der gastgeber berechnet wird: mitglieder und abgeschlossene termine
        // - `nextHostProvider` selbst neu zu laden reicht nicht, er rechnet
        //   nur mit dem, was die quellen schon geliefert haben (auch fehler)
        // - `invalidate` verwirft den alten stand, die quelle startet neu
        onRetry: () {
          ref.invalidate(allUsersProvider);
          ref.invalidate(pastEventsProvider);
        },
      ),
      data: (host) => _viewFor(context, ref, nextHost: host, myUid: myUid),
    );
  }

  /// vier fälle, von „nichts zu tun“ bis „termin ansetzen“
  Widget _viewFor(
    BuildContext context,
    WidgetRef ref, {
    required UserModel? nextHost,
    required String? myUid,
  }) {
    // fall 1: noch niemand registriert -> es gibt keinen gastgeber
    if (nextHost == null) {
      return const EmptyState(
        icon: Icons.group_outlined,
        title: 'Noch keine Mitglieder',
      );
    }

    // fall 2: jemand anderes ist dran -> nur anzeigen, wer
    final isMyTurn = nextHost.uid == myUid;
    if (!isMyTurn) {
      return EmptyState(
        icon: Icons.event_outlined,
        title: 'Noch kein Termin',
        message:
            'Als Nächstes lädt ${nextHost.displayName} ein '
            'und legt den Termin fest.',
      );
    }

    // fall 3: ich bin dran, aber ohne adresse
    // -> erst ins profil, sonst wüsste niemand, wohin
    if (!nextHost.hasAddress) {
      return EmptyState(
        icon: Icons.home_outlined,
        title: 'Du bist als Nächstes Gastgeber:in',
        message:
            'Trag zuerst deine Adresse im Profil ein, '
            'damit alle wissen, wohin sie kommen.',
        actionLabel: 'Zum Profil',
        onAction: () => context.go(AppRoutes.profile),
      );
    }

    // fall 4: ich bin dran und habe eine adresse -> termin ansetzen
    final isBusy = ref.watch(eventControllerProvider).isLoading;
    return EmptyState(
      icon: Icons.celebration_outlined,
      title: 'Du bist als Nächstes Gastgeber:in',
      message: 'Leg Datum und Uhrzeit für den nächsten Spieleabend fest.',
      actionLabel: isBusy ? 'Wird angelegt …' : 'Termin ansetzen',
      onAction: isBusy ? null : () => _pickDateAndCreate(context, ref),
    );
  }

  /// datum wählen lassen und damit den termin anlegen.
  /// - wer die auswahl abbricht, legt nichts an
  Future<void> _pickDateAndCreate(BuildContext context, WidgetRef ref) async {
    final date = await pickDateTime(context);
    if (date != null) {
      await ref.read(eventControllerProvider.notifier).create(date);
    }
  }
}
