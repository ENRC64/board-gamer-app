import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/rating_summary_model.dart';
import '../../../core/theme/app_spacing.dart';
import '../data/rating_providers.dart';
import 'rating_dialog.dart';

/// Öffnet die Übersicht der Durchschnittsbewertungen eines Termins.
Future<void> showRatingSummaryDialog(BuildContext context, String eventId) {
  return showDialog<void>(
    context: context,
    builder: (_) => RatingSummaryDialog(eventId: eventId),
  );
}

/// Dialog „Bewertung“ (nur lesen): Durchschnitt je Kategorie, anonym.
/// - Werte kommen live aus der Zusammenfassung des Termins
class RatingSummaryDialog extends ConsumerWidget {
  const RatingSummaryDialog({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary =
        ref.watch(ratingSummaryProvider(eventId)).value ??
        RatingSummaryModel.empty;

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.lg,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      title: const Center(child: Text('Bewertung')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(),
          _AverageRow(
            label: 'Gastgeber:in',
            keyPrefix: 'host',
            value: summary.hostAverage,
          ),
          _AverageRow(
            label: 'Essen',
            keyPrefix: 'food',
            value: summary.foodAverage,
          ),
          _AverageRow(
            label: 'Abend allgemein',
            keyPrefix: 'evening',
            value: summary.eveningAverage,
          ),
          const Divider(),
        ],
      ),
      actions: [
        FilledButton(
          key: const Key('ratingSummaryCloseButton'),
          style: compactDialogButtonStyle,
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Schließen'),
        ),
      ],
    );
  }
}

/// Eine Zeile: Kategorie links, Durchschnitt („★ 4,3“) rechts.
class _AverageRow extends StatelessWidget {
  const _AverageRow({
    required this.label,
    required this.keyPrefix,
    required this.value,
  });

  final String label;
  final String keyPrefix;
  final double? value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(child: Text(label, softWrap: false)),
          Icon(Icons.star, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.xs),
          Text(
            RatingSummaryModel.format(value),
            key: Key('average-$keyPrefix'),
            style: theme.textTheme.titleMedium,
          ),
        ],
      ),
    );
  }
}
