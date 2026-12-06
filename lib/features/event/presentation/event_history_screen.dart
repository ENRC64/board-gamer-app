import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/clock_provider.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../auth/data/auth_repository.dart';
import '../data/event_providers.dart';
import 'event_card.dart';

/// Verlauf: abgeschlossene Spieleabende, neueste zuerst.
class EventHistoryScreen extends ConsumerWidget {
  const EventHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pastEvents = ref.watch(pastEventsProvider);
    final myUid = ref.watch(authStateProvider).value?.uid;
    final now = ref.watch(clockProvider).value ?? DateTime.now();

    return Scaffold(
      appBar: AppBar(title: const Text('Verlauf')),
      body: pastEvents.when(
        loading: () => const LoadingIndicator(message: 'Verlauf wird geladen'),
        error: (_, _) => ErrorView(
          message: 'Verlauf konnte nicht geladen werden.',
          onRetry: () => ref.invalidate(pastEventsProvider),
        ),
        data: (events) => events.isEmpty
            ? const EmptyState(
                icon: Icons.calendar_month_outlined,
                title: 'Noch keine abgeschlossenen Abende',
              )
            : ListView.separated(
                key: const Key('historyList'),
                padding: const EdgeInsets.all(AppSpacing.md),
                itemCount: events.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (_, i) => EventCard(
                  event: events[i],
                  now: now,
                  isHost: events[i].hostId == myUid,
                ),
              ),
      ),
    );
  }
}
