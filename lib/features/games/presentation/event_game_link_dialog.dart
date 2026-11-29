import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/event_game_link_model.dart';
import '../../../core/models/game_suggestion_model.dart';
import '../../../core/models/user_model.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../auth/data/auth_repository.dart';
import '../../event/data/event_failure.dart';
import '../../event/data/event_repository.dart';
import '../../profile/data/user_repository.dart';
import '../data/event_game_link_providers.dart';
import 'event_game_link_controller_provider.dart';

/// Öffnet den Dialog zum Zuordnen eines Spiels zu geplanten Terminen.
Future<void> showEventGameLinkDialog(
  BuildContext context, {
  required GameSuggestionModel suggestion,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => EventGameLinkDialog(suggestion: suggestion),
  );
}

/// Dialog mit einer Checkbox je geplantem Termin (nach Datum sortiert).
/// Angehakt = zugeordnet; entfernen darf nur der User, der zugeordnet hat.
class EventGameLinkDialog extends ConsumerWidget {
  const EventGameLinkDialog({super.key, required this.suggestion});

  final GameSuggestionModel suggestion;

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    String eventId,
    bool assign,
  ) async {
    final controller = ref.read(eventGameLinkControllerProvider.notifier);
    final ok = assign
        ? await controller.link(eventId, suggestion.id)
        : await controller.unlink(eventId, suggestion.id);
    if (!context.mounted || ok) return;
    final error = ref.read(eventGameLinkControllerProvider).error;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error is EventFailure
              ? error.message
              : 'Der Vorschlag konnte nicht gespeichert werden.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(plannedEventsProvider);
    final eventLinks = events.hasValue
        ? {
            for (final event in events.requireValue)
              event.id: ref.watch(eventLinksProvider(event.id)),
          }
        : <String, AsyncValue<List<EventGameLinkModel>>>{};
    final users = ref.watch(allUsersProvider);
    final uid = ref.watch(authStateProvider).value?.uid;
    final busy = ref.watch(eventGameLinkControllerProvider).isLoading;
    final linkError = eventLinks.values.any((value) => value.hasError);
    final linksLoading = eventLinks.values.any((value) => !value.hasValue);

    Widget body;
    if (events.hasError || linkError) {
      body = ErrorView(
        message: 'Die Termine konnten nicht geladen werden.',
        onRetry: () {
          ref.invalidate(plannedEventsProvider);
          for (final event in events.value ?? []) {
            ref.invalidate(eventLinksProvider(event.id));
          }
        },
      );
    } else if (!events.hasValue || linksLoading) {
      body = const LoadingIndicator(message: 'Lade Termine …');
    } else if (events.requireValue.isEmpty) {
      body = const EmptyState(
        icon: Icons.event_busy_outlined,
        title: 'Keine geplanten Termine',
        message:
            'Sobald ein Termin geplant ist, kannst du das Spiel '
            'vorschlagen.',
      );
    } else {
      final names = <String, String>{
        for (final user in users.value ?? <UserModel>[])
          user.uid: user.displayName,
      };
      final linkUsers = <String, String>{
        for (final entry in eventLinks.entries)
          for (final link in entry.value.requireValue)
            if (link.suggestionId == suggestion.id)
              link.eventId: link.assignedByUserId,
      };
      body = ListView(
        shrinkWrap: true,
        children: [
          for (final event in events.requireValue)
            _eventTile(
              event.id,
              event.date,
              linkUsers[event.id],
              uid,
              names,
              busy,
              context,
              ref,
            ),
        ],
      );
    }

    return AlertDialog(
      title: Text('„${suggestion.title}“ vorschlagen'),
      content: SizedBox(width: double.maxFinite, child: body),
      actions: [
        TextButton(
          key: const Key('closeLinkDialogButton'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Schließen'),
        ),
      ],
    );
  }

  Widget _eventTile(
    String eventId,
    DateTime date,
    String? linkedBy,
    String? uid,
    Map<String, String> names,
    bool busy,
    BuildContext context,
    WidgetRef ref,
  ) {
    final assigned = linkedBy != null;
    final foreign = assigned && linkedBy != uid;
    String? subtitle;
    if (foreign) {
      subtitle =
          'Bereits von ${names[linkedBy] ?? 'einem anderen User'} vorgeschlagen – '
          'nur dieser User kann den Vorschlag entfernen.';
    } else if (assigned) {
      subtitle = 'Von dir vorgeschlagen';
    }
    return CheckboxListTile(
      key: Key('linkEvent-$eventId'),
      value: assigned,
      onChanged: busy || foreign
          ? null
          : (value) => _toggle(context, ref, eventId, value ?? false),
      title: Text('${AppDate.longDate(date)}, ${AppDate.time(date)}'),
      subtitle: subtitle == null ? null : Text(subtitle),
      controlAffinity: ListTileControlAffinity.leading,
    );
  }
}
