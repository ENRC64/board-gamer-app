import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';

/// (Enrico) einheitliche anzeige, solange ein screen daten lädt.
/// - drehender kreis in der mitte, darunter optional ein text wie
///   „termin wird geladen“
/// - man sieht, dass die app arbeitet und nicht hängt
///
/// technisch:
/// - jeder screen zeigt das im fall `when(loading: …)`
/// - `message!`: das `!` sagt „ist hier sicher nicht null“, weil die
///   zeile nur bei `message != null` eingefügt wird
class LoadingIndicator extends StatelessWidget {
  const LoadingIndicator({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          if (message != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(message!, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ],
      ),
    );
  }
}
