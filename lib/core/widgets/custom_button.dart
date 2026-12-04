import 'package:material_ui/material_ui.dart';

/// (Enrico) großer knopf mit eingebautem ladezustand, z. b. „anmelden“
/// oder „speichern“.
/// - während etwas gespeichert oder geschickt wird, zeigt er einen
///   ladekreis statt des textes und ist gesperrt
///   -> man sieht, dass etwas passiert, und kann nicht doppelt tippen
/// - zwei varianten: gefüllt (hauptaktion) und nur umrandet ([outlined],
///   nebenaktion wie „abmelden“)
///
/// technisch:
/// - `StatelessWidget`: ob geladen wird, sagt der screen über [isLoading]
/// - nutzt die eingebauten material-knöpfe; deren aussehen kommt aus dem
///   theme (`app_theme.dart`)
class CustomButton extends StatelessWidget {
  const CustomButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.outlined = false,
  });

  final String label;

  /// was beim tippen passiert; `null` = knopf gesperrt
  final VoidCallback? onPressed;
  final bool isLoading;

  /// optionales symbol vor dem text
  final IconData? icon;

  /// `true` = nur umrandet statt gefüllt
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    // inhalt: ladekreis oder text
    // - farbe des kreises passend zur variante, damit er sichtbar bleibt
    //   (auf gefülltem knopf hell, auf umrandetem in der grundfarbe)
    final Widget content = isLoading
        ? SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: outlined ? scheme.primary : scheme.onPrimary,
            ),
          )
        : Text(label);

    // während des ladens gesperrt
    final onPressedUnlessLoading = isLoading ? null : onPressed;

    // symbol nur, wenn eins angegeben ist und gerade nicht geladen wird
    // (neben dem ladekreis wäre es überflüssig)
    final showIcon = icon != null && !isLoading;

    if (outlined) {
      return showIcon
          ? OutlinedButton.icon(
              onPressed: onPressedUnlessLoading,
              icon: Icon(icon),
              label: content,
            )
          : OutlinedButton(onPressed: onPressedUnlessLoading, child: content);
    }
    return showIcon
        ? FilledButton.icon(
            onPressed: onPressedUnlessLoading,
            icon: Icon(icon),
            label: content,
          )
        : FilledButton(onPressed: onPressedUnlessLoading, child: content);
  }
}
