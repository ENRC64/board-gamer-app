import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/event_model.dart';
import '../../../core/models/rating_model.dart';
import '../../../core/theme/app_spacing.dart';
import '../../auth/data/auth_repository.dart';
import '../data/rating_providers.dart';

/// Dialog-Buttons ohne die volle Breite aus dem Theme, damit sie in einer
/// Reihe stehen (rechts der bestätigende Button).
final compactDialogButtonStyle = ButtonStyle(
  minimumSize: WidgetStateProperty.all(const Size(0, 40)),
);

/// Öffnet den Bewertungsdialog für einen abgeschlossenen Termin.
Future<void> showRatingDialog(BuildContext context, EventModel event) {
  return showDialog<void>(
    context: context,
    builder: (_) => RatingDialog(event: event),
  );
}

/// Dialog „Bewertung“: drei Kategorien mit je 1 bis 5 Sternen.
/// - „Abbrechen“ schließt den Dialog, die Eingaben werden verworfen
/// - „Ok“ ist erst aktiv, wenn jede Kategorie mindestens einen Stern hat,
///   und öffnet eine Rückfrage; erst „Ja“ speichert die Bewertung
class RatingDialog extends ConsumerStatefulWidget {
  const RatingDialog({super.key, required this.event});

  final EventModel event;

  @override
  ConsumerState<RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends ConsumerState<RatingDialog> {
  int _host = 0;
  int _food = 0;
  int _evening = 0;
  bool _saving = false;

  bool get _complete => _host > 0 && _food > 0 && _evening > 0;

  /// Rückfrage; bei „Ja“ speichern und den Dialog schließen.
  Future<void> _confirmAndSubmit() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Soll die Bewertung abgesendet werden?'),
        actions: [
          TextButton(
            key: const Key('ratingConfirmNo'),
            style: compactDialogButtonStyle,
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Nein'),
          ),
          FilledButton(
            key: const Key('ratingConfirmYes'),
            style: compactDialogButtonStyle,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Ja'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null) return;

    // Navigator und Messenger vor dem `await` holen
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await ref
          .read(ratingRepositoryProvider)
          .submitRating(
            event: widget.event,
            reviewerId: uid,
            hostRating: _host,
            foodRating: _food,
            eveningRating: _evening,
          );
      navigator.pop();
    } catch (error) {
      if (mounted) setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Buttons in einer Reihe: das Theme macht Buttons sonst volle Breite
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
          _StarRow(
            label: 'Gastgeber:in',
            keyPrefix: 'host',
            value: _host,
            onChanged: (v) => setState(() => _host = v),
          ),
          _StarRow(
            label: 'Essen',
            keyPrefix: 'food',
            value: _food,
            onChanged: (v) => setState(() => _food = v),
          ),
          _StarRow(
            label: 'Abend allgemein',
            keyPrefix: 'evening',
            value: _evening,
            onChanged: (v) => setState(() => _evening = v),
          ),
          const Divider(),
        ],
      ),
      actions: [
        TextButton(
          key: const Key('ratingCancelButton'),
          style: compactDialogButtonStyle,
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          key: const Key('ratingOkButton'),
          style: compactDialogButtonStyle,
          onPressed: _complete && !_saving ? _confirmAndSubmit : null,
          child: const Text('Ok'),
        ),
      ],
    );
  }
}

/// Eine Zeile: Bezeichnung links, fünf antippbare Sterne rechts.
class _StarRow extends StatelessWidget {
  const _StarRow({
    required this.label,
    required this.keyPrefix,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String keyPrefix;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(child: Text(label, softWrap: false)),
          for (
            var star = RatingModel.minStars;
            star <= RatingModel.maxStars;
            star++
          )
            IconButton(
              key: Key('star-$keyPrefix-$star'),
              onPressed: () => onChanged(star),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 26, height: 32),
              iconSize: 22,
              color: color,
              tooltip: '$star von ${RatingModel.maxStars} Sternen',
              icon: Icon(star <= value ? Icons.star : Icons.star_outline),
            ),
        ],
      ),
    );
  }
}
