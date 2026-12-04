import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/event_model.dart';
import '../auth/data/auth_repository.dart';
import '../event/data/event_repository.dart';
import '../food/data/food_vote_reader.dart';
import '../food/domain/food_reminder.dart';
import 'notification_service.dart';
import 'status_notifications.dart';

/// (Enrico) benachrichtigungen rund um die essensabstimmung.
/// - damit rechtzeitig feststeht, was bestellt wird, braucht es drei hinweise:
///   1. mitglieder, die noch nicht abgestimmt haben: erinnerung 24 h vor
///      der frist -> verschwindet, sobald man abgestimmt hat
///   2. gastgeber: hinweis zur frist, dass das ergebnis feststeht
///      -> er kann einen lieferdienst aussuchen
///   3. gastgeber, app läuft gerade: hinweis, sobald das ergebnis
///      eingetragen wird, mit der gewählten richtung
///
/// technisch:
/// - 1 und 2 werden bei android eingeplant
///   -> erscheinen auch, wenn die app zu dem zeitpunkt geschlossen ist
/// - wann genau, rechnet `food_reminder.dart`; hier wird nur eingeplant,
///   ersetzt oder gelöscht
/// - beide provider haben keinen wert (`void`), sie arbeiten im hintergrund
///   und werden von der app-shell eingeschaltet (`ref.watch`)

/// feste ids für die drei benachrichtigungen.
/// - plant die app eine erinnerung neu (z. b. nach dem verschieben des
///   termins), ersetzt sie die alte mit derselben id
///   -> es gibt nie zwei erinnerungen für denselben zweck
abstract final class FoodReminderIds {
  static const voter = 7001;
  static const hostDeadline = 7002;
  static const hostResult = 7003;
}

/// liefert „jetzt“ als funktion; in tests durch eine feste zeit ersetzt.
/// - bewusst nicht der `clockProvider`: der tickt alle 30 sekunden und
///   würde das einplanen jedes mal neu anstoßen
/// - hier zählt nur „jetzt“ im moment des einplanens
final nowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// hält die geplanten erinnerungen (punkt 1 und 2) aktuell.
/// - läuft neu, sobald sich termin, anmeldung oder die eigene stimme ändert
///   (alles, was hier mit `ref.watch` beobachtet wird)
/// - jedes mal wird neu entschieden: einplanen (bzw. ersetzen) oder löschen
final foodReminderSyncProvider = Provider<void>((ref) {
  final notifications = ref.watch(notificationServiceProvider);
  final myUid = ref.watch(authStateProvider).value?.uid;
  final event = ref.watch(nextEventProvider).value;

  // abgemeldet oder kein termin -> keine erinnerungen
  if (myUid == null || event == null) {
    notifications.cancel(FoodReminderIds.voter);
    notifications.cancel(FoodReminderIds.hostDeadline);
    return;
  }

  // solange unbekannt ist, ob schon abgestimmt wurde, nichts ändern
  // -> sonst würde kurz nach dem start eine erinnerung eingeplant, die
  //    gleich danach wieder gelöscht wird
  final hasVoted = ref.watch(hasVotedForFoodProvider(event.id)).value;
  if (hasVoted == null) return;

  final now = ref.read(nowProvider)();

  // punkt 1: erinnerung für mitglieder, die noch nicht abgestimmt haben
  _scheduleOrCancel(
    notifications,
    id: FoodReminderIds.voter,
    time: FoodReminderRules.voterReminderTime(
      event: event,
      hasVoted: hasVoted,
      now: now,
    ),
    title: 'Essensabstimmung',
    body:
        'Noch 24 Stunden: Wähle deine Lieblingsessensrichtung '
        'für den Spieleabend.',
  );

  // punkt 2: hinweis an den gastgeber zur frist
  _scheduleOrCancel(
    notifications,
    id: FoodReminderIds.hostDeadline,
    time: FoodReminderRules.hostResultTime(
      event: event,
      myUid: myUid,
      now: now,
    ),
    title: 'Essensabstimmung beendet',
    body:
        'Das Ergebnis steht fest. Öffne die App und such einen '
        'passenden Lieferdienst aus.',
  );
});

/// plant eine benachrichtigung für [time] ein oder löscht sie.
/// - [time] ist `null`, wenn sie nicht (mehr) nötig ist, z. b. weil schon
///   abgestimmt wurde oder der zeitpunkt vorbei ist -> löschen
void _scheduleOrCancel(
  NotificationService notifications, {
  required int id,
  required DateTime? time,
  required String title,
  required String body,
}) {
  if (time == null) {
    notifications.cancel(id);
  } else {
    notifications.schedule(id: id, title: title, body: body, at: time);
  }
}

/// punkt 3: meldet dem gastgeber sofort, wenn das ergebnis eingetragen wird.
/// - eigener provider, weil hier nicht ein zustand zählt, sondern der
///   moment des wechsels „noch kein ergebnis -> ergebnis“
/// - darum `ref.listen`: liefert den alten und den neuen stand des termins
final foodResultNotifierProvider = Provider<void>((ref) {
  final myUid = ref.watch(authStateProvider).value?.uid;
  if (myUid == null) return;

  ref.listen<AsyncValue<EventModel?>>(nextEventProvider, (previous, next) {
    final before = previous?.value;
    final after = next.value;
    if (after == null || after.hostId != myUid) return; // nur für gastgeber
    if (!_resultJustArrived(before, after)) return;

    final result = after.selectedFoodCategory;
    const title = 'Ergebnis der Essensabstimmung';
    final isAppOpen = ref.read(isAppInForegroundProvider)();
    if (isAppOpen) {
      showInAppHint('$title: $result');
    } else {
      ref
          .read(notificationServiceProvider)
          .show(
            id: FoodReminderIds.hostResult,
            title: title,
            body: 'Die Mehrheit wünscht sich: $result',
          );
    }
  });
});

/// ist das ergebnis gerade eben eingetragen worden?
/// - nur bei demselben termin: wechselt der termin (z. b. beim app-start
///   oder nach einem neuen termin), ist das kein „neues“ ergebnis
///   -> sonst käme der hinweis nach jedem start erneut
/// - vorher kein ergebnis, jetzt eins -> ja
bool _resultJustArrived(EventModel? before, EventModel after) {
  final isSameEvent = before != null && before.id == after.id;
  if (!isSameEvent) return false;
  final hadNoResult = before.selectedFoodCategory == null;
  final hasResultNow = after.selectedFoodCategory != null;
  return hadNoResult && hasResultNow;
}
