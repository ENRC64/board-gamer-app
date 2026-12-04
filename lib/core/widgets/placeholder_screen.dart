import 'package:material_ui/material_ui.dart';

import 'empty_state.dart';

/// (Enrico) platzhalter-seite „bald verfügbar“ für bereiche, die noch
/// fehlen.
/// - so ist die leiste unten schon vollständig, und kein tippen führt ins
///   leere
/// - [hint] sagt, was hier später kommt
///
/// technisch:
/// - eine ganze seite (`Scaffold` mit titelleiste), der inhalt ist der
///   vorhandene [EmptyState]
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({
    super.key,
    required this.title,
    required this.icon,
    required this.hint,
  });

  final String title;
  final IconData icon;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: EmptyState(icon: icon, title: 'Bald verfügbar', message: hint),
    );
  }
}
