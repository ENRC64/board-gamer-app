import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';

/// (Enrico) einheitliche anzeige, wenn etwas nicht geladen werden konnte.
/// - rotes symbol, kurze erklärung und, falls möglich, „erneut versuchen“
/// - überall gleich -> nutzer erkennen einen fehler sofort und wissen,
///   was sie tun können (z. b. bei kurz fehlendem internet)
///
/// technisch:
/// - jeder screen zeigt das im fehlerfall seines `when(error: …)`
/// - [onRetry] lädt die daten neu; ohne [onRetry] gibt es keinen knopf
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          // nur so hoch wie der inhalt, damit `Center` ihn mittig setzt
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 64, color: theme.colorScheme.error),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              style: theme.textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Erneut versuchen'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
