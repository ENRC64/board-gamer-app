import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/placeholder_screen.dart';

/// (Enrico) bereich „essen“ in der leiste unten, noch ein platzhalter.
/// - hier sollen später alle über die essensrichtung abstimmen und der
///   gastgeber die bestellung auslösen
/// - bis dahin steht hier nur ein hinweis „bald verfügbar“, damit die
///   navigation schon vollständig ist und nichts ins leere führt
class FoodScreen extends StatelessWidget {
  const FoodScreen({super.key});

  @override
  Widget build(BuildContext context) => const PlaceholderScreen(
    title: 'Essen',
    icon: Icons.restaurant_outlined,
    hint: 'Essensrichtung wählen und bestellen folgt in Sprint 3.',
  );
}
