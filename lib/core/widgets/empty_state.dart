import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';

/// (Enrico) einheitliche anzeige, wenn es (noch) nichts zu zeigen gibt,
/// z. b. „noch kein termin“.
/// - großes symbol, überschrift, optional erklärung und ein knopf
/// - ein leerer screen würde wie ein fehler wirken; so weiß man, warum
///   nichts da ist und was als nächstes zu tun ist
///
/// technisch:
/// - mittig, nur so hoch wie der inhalt (`MainAxisSize.min`)
/// - knopf nur, wenn [actionLabel] und [onAction] beide gesetzt sind
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: theme.colorScheme.outline),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                message!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.lg),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
