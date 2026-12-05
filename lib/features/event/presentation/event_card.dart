import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/event_model.dart';
import '../../../core/models/rating_summary_model.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_utils.dart';
import '../data/rating_providers.dart';
import 'rating_dialog.dart';
import 'rating_summary_dialog.dart';

/// (Enrico) karte auf der startseite mit allem, was man zum nächsten
/// spieleabend wissen muss.
/// - wann: datum, uhrzeit und countdown („in 3 tagen und 4 stunden“)
/// - wo: gastgeber und adresse, dazu ein knopf, der die karten-app öffnet
/// - in welchem zustand: etikett „geplant“, „läuft gerade“ oder
///   „abgeschlossen“
///
/// technisch:
/// - `StatelessWidget`: die karte hat keinen eigenen zustand, sie zeigt nur
///   an, was sie von außen bekommt
/// - „jetzt“ ([now]) kommt von außen statt aus `DateTime.now()`
///   -> der screen aktualisiert es regelmäßig, der countdown läuft mit
///   -> in tests lässt sich eine feste uhrzeit übergeben
class EventCard extends StatelessWidget {
  const EventCard({
    super.key,
    required this.event,
    required this.now,
    required this.isHost,
  });

  final EventModel event;
  final DateTime now;

  /// ist der angemeldete nutzer selbst der gastgeber? dann steht „(du)“
  /// hinter dem namen.
  final bool isHost;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textStyles = theme.textTheme;

    // countdown nur vor dem abend
    // -> läuft der abend schon oder ist er vorbei, ist „in 0 minuten“ sinnlos
    final showCountdown = event.status == EventStatus.planned;
    final hostLabel = isHost ? '${event.hostName} (du)' : event.hostName;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: StatusChip(status: event.status)),
                if (event.status == EventStatus.completed) ...[
                  const SizedBox(width: AppSpacing.sm),
                  _RatingButton(event: event, isHost: isHost),
                ],
              ],
            ),
            if (event.status == EventStatus.completed) ...[
              const SizedBox(height: AppSpacing.xs),
              _RatingSummaryRow(eventId: event.id),
            ],
            const SizedBox(height: AppSpacing.md),

            // wann
            Text(AppDate.longDate(event.date), style: textStyles.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(AppDate.time(event.date), style: textStyles.titleMedium),
            // `if (...) ...[ ]` fügt mehrere widgets nur unter der bedingung ein
            if (showCountdown) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                AppDate.countdown(event.date, now),
                key: const Key('countdown'),
                style: textStyles.bodyLarge?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const Divider(height: AppSpacing.xl),

            // wo
            _InfoRow(
              icon: Icons.person_outline,
              label: 'Gastgeber:in',
              value: hostLabel,
            ),
            const SizedBox(height: AppSpacing.md),
            _InfoRow(
              icon: Icons.home_outlined,
              label: 'Adresse',
              value: event.address,
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              key: const Key('mapsButton'),
              onPressed: () => _openMaps(context),
              icon: const Icon(Icons.map_outlined),
              label: const Text('In Karten öffnen'),
            ),
          ],
        ),
      ),
    );
  }

  /// öffnet die adresse in google maps (app, sonst browser).
  /// - so muss niemand die adresse abtippen, um den weg zu finden
  /// - klappt das nicht (z. b. keine passende app), erscheint unten ein
  ///   kurzer hinweis
  Future<void> _openMaps(BuildContext context) async {
    // den „messenger“ für hinweise vor dem `await` holen
    // -> nach dem warten ist der screen evtl. schon weg, dann darf
    //    `context` nicht mehr benutzt werden
    final messenger = ScaffoldMessenger.of(context);
    final opened = await launchUrl(
      mapsUri(event.address),
      // in einer eigenen app öffnen, nicht in einem fenster innerhalb der app
      mode: LaunchMode.externalApplication,
    );
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Karten-App konnte nicht geöffnet werden.'),
        ),
      );
    }
  }
}

/// Button „Bewertung“ (nur bei abgeschlossenen Terminen).
/// - inaktiv für den Gastgeber, wenn schon bewertet wurde und solange noch
///   unklar ist, ob bewertet wurde (Ladezustand)
/// - sonst öffnet er den Bewertungsdialog
class _RatingButton extends ConsumerWidget {
  const _RatingButton({required this.event, required this.isHost});

  final EventModel event;
  final bool isHost;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasRated = ref.watch(hasRatedProvider(event.id)).value;
    final alreadyRated = !isHost && hasRated == true;
    final enabled = !isHost && hasRated == false;

    return OutlinedButton.icon(
      key: const Key('ratingButton'),
      onPressed: enabled ? () => showRatingDialog(context, event) : null,
      icon: Icon(alreadyRated ? Icons.check : Icons.star_outline, size: 16),
      label: Text(alreadyRated ? 'Bewertet' : 'Bewertung'),
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        minimumSize: const Size(0, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: Theme.of(context).textTheme.labelMedium,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      ),
    );
  }
}

/// Zeile „Gesamtbewertung: ★ 4,3 (5)“ unter dem Status (nur bei
/// abgeschlossenen Terminen).
/// - Durchschnitt aller Kategorien, in Klammern die Anzahl der Bewertungen
/// - ohne Bewertungen „Gesamtbewertung: –“
/// - antippen öffnet den Dialog mit den Durchschnitten je Kategorie
class _RatingSummaryRow extends ConsumerWidget {
  const _RatingSummaryRow({required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final summary =
        ref.watch(ratingSummaryProvider(eventId)).value ??
        RatingSummaryModel.empty;
    final style = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final text = summary.count > 0
        ? '★ ${RatingSummaryModel.format(summary.overallAverage)} '
              '(${summary.count})'
        : '–';

    return InkWell(
      key: const Key('ratingSummaryRow'),
      onTap: () => showRatingSummaryDialog(context, eventId),
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Text.rich(
          // Label klein und normal; der Wert fett, größer und in der
          // Primärfarbe, damit erkennbar ist, dass man tippen kann
          TextSpan(
            text: 'Gesamtbewertung: ',
            children: [
              TextSpan(
                text: text,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: (style?.fontSize ?? 12) + 2,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
          style: style,
        ),
      ),
    );
  }
}

/// eine zeile mit symbol links, kleiner überschrift und wert darunter.
/// - z. b. haus-symbol, „adresse“, „musterstraße 1, 12345 berlin“
/// - eigenes widget, weil die karte es zweimal gleich braucht
class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mutedColor = theme.colorScheme.onSurfaceVariant;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: mutedColor),
        const SizedBox(width: AppSpacing.md),
        // `Expanded`: der text nimmt den restlichen platz und bricht bei
        // langen adressen um, statt über den rand zu laufen
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(color: mutedColor),
              ),
              Text(value, style: theme.textTheme.bodyLarge),
            ],
          ),
        ),
      ],
    );
  }
}

/// farbiges etikett für den zustand des termins.
/// - auf einen blick erkennbar, ob der abend noch kommt, läuft oder vorbei ist
/// - farben kommen aus dem farbschema der app (keine festen farben)
///   -> passt automatisch zu hell- und dunkelmodus
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});

  final EventStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    // je zustand: text, hintergrund, schriftfarbe, symbol
    // - `switch` mit `=>` liefert direkt einen wert
    // - `(a, b, c, d)` ist ein record: mehrere werte auf einmal, die links
    //   gleich in einzelne variablen aufgeteilt werden
    final (label, background, foreground, icon) = switch (status) {
      EventStatus.planned => (
        'Geplant',
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
        Icons.schedule,
      ),
      EventStatus.active => (
        'Läuft gerade',
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
        Icons.play_circle_outline,
      ),
      EventStatus.completed => (
        'Abgeschlossen',
        scheme.surfaceContainerHighest,
        scheme.onSurfaceVariant,
        Icons.check_circle_outline,
      ),
      EventStatus.cancelled => (
        'Abgesagt',
        scheme.errorContainer,
        scheme.onErrorContainer,
        Icons.event_busy_outlined,
      ),
    };

    return Chip(
      avatar: Icon(icon, size: 18, color: foreground),
      label: Text(label),
      labelStyle: TextStyle(color: foreground),
      backgroundColor: background,
      side: BorderSide.none,
    );
  }
}
