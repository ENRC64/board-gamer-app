import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/event_model.dart';
import '../../../core/providers/clock_provider.dart';
import '../../event/data/event_providers.dart';
import '../domain/food_voting.dart';
import 'food_vote_repository.dart';

/// (Enrico) trägt nach der frist das ergebnis der essensabstimmung ein.
/// - gibt es eine klare mehrheit, wird sie automatisch zum ergebnis
///   -> niemand muss dafür etwas antippen
/// - bei gleichstand oder ganz ohne stimmen passiert hier nichts
///   -> dann entscheidet der gastgeber selbst
///
/// technisch:
/// - die app hat keinen eigenen server, der zur frist „aufwacht“
///   -> stattdessen prüft jede laufende app, ob die frist vorbei ist und
///      noch kein ergebnis eingetragen wurde, und trägt es dann ein
/// - schreiben mehrere handys gleichzeitig, schreiben alle denselben wert
///   -> das ist harmlos; danach steht das ergebnis fest und keiner schreibt
///      mehr
/// - läuft neu, sobald sich termin, stimmen oder uhrzeit ändern (alles,
///   was hier mit `ref.watch` beobachtet wird); die uhr tickt alle 30 s
/// - hat keinen wert (`void`), arbeitet im hintergrund und wird von der
///   app-shell eingeschaltet (`ref.watch`)
final foodResultSyncProvider = Provider<void>((ref) {
  final event = ref.watch(nextEventProvider).value;
  final now = ref.watch(clockProvider).value;
  if (event == null || now == null) return;

  // ergebnis steht schon fest -> nichts zu tun
  if (event.selectedFoodCategory != null) return;

  // nur geplante termine, und erst nach der frist
  final isStillPlanned = event.status == EventStatus.planned;
  if (!isStillPlanned || FoodVoting.isOpen(event, now)) return;

  // solange die stimmen noch laden, nichts tun
  final votes = ref.watch(foodVotesProvider(event.id)).value;
  if (votes == null) return;

  // nur bei klarer mehrheit (genau eine richtung vorn)
  final leading = FoodVoting.leadingCategories(votes);
  if (leading.length != 1) return;

  _saveResult(ref, event.id, leading.single);
});

/// speichert das ergebnis und schluckt fehler.
/// - klappt es nicht (z. b. kein netz), versucht es die app beim nächsten
///   tick der uhr erneut -> hier muss niemand eine fehlermeldung sehen
Future<void> _saveResult(Ref ref, String eventId, String category) async {
  try {
    await ref
        .read(foodVoteRepositoryProvider)
        .saveResult(eventId: eventId, category: category);
  } on Exception {
    // bewusst leer, siehe oben
  }
}
