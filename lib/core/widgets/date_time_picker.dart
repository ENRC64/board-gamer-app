import 'package:material_ui/material_ui.dart';

/// (Enrico) zwei kleine dialoge, die mehrere screens brauchen: datum mit
/// uhrzeit wählen und eine ja/nein-frage.
/// - beide nutzen die eingebauten dialoge von flutter, darum sehen sie aus
///   wie im rest des systems
///
/// datum und uhrzeit nacheinander wählen lassen, z. b. für einen termin.
/// - zuerst kalender, dann uhr; zurück kommt beides als ein [DateTime]
/// - `null`, wenn einer der dialoge abgebrochen wurde
/// - vorschlag ohne [initial]: in 14 tagen um 19 uhr
///   -> typischer abstand und typische uhrzeit eines spieleabends
/// - wählbar ist nur heute bis in einem jahr
Future<DateTime?> pickDateTime(
  BuildContext context, {
  DateTime? initial,
}) async {
  final now = DateTime.now();
  final start = initial ?? DateTime(now.year, now.month, now.day + 14, 19);
  final date = await showDatePicker(
    context: context,
    initialDate: start.isBefore(now) ? now : start,
    firstDate: now,
    lastDate: now.add(const Duration(days: 365)),
    helpText: 'Datum wählen',
  );
  // `context.mounted`: ist der screen inzwischen weg, keinen zweiten
  // dialog mehr öffnen
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(start),
    helpText: 'Uhrzeit wählen',
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

/// einfacher ja/nein-dialog, z. b. „abend starten?“.
/// - `true`, wenn bestätigt; `false` bei „abbrechen“ oder tippen daneben
/// - [destructive]: bestätigungsknopf in rot, für schritte, die sich nicht
///   rückgängig machen lassen (z. b. absagen)
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final scheme = Theme.of(context).colorScheme;
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                  minimumSize: const Size(64, 40),
                )
              : FilledButton.styleFrom(minimumSize: const Size(64, 40)),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  // tippen neben den dialog schließt ihn ohne wert -> wie „abbrechen“
  return result ?? false;
}
