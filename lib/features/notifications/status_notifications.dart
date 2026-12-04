import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/status_message_model.dart';
import '../../core/theme/app_spacing.dart';
import '../auth/data/auth_repository.dart';
import '../event/data/event_repository.dart';
import '../status/data/status_repository.dart';
import 'notification_service.dart';

/// (Enrico) meldet neue statusmeldungen der anderen, z. b. „anna: +15 min“.
/// - wer zum spieleabend unterwegs ist, soll eine verspätung mitbekommen,
///   ohne die app offen zu haben
/// - app gerade offen -> kurzer hinweis unten in der app
/// - app im hintergrund -> benachrichtigung auf dem handy
/// - eigene meldungen werden nicht gemeldet, die kennt man ja schon
///
/// technisch:
/// - ein provider ohne wert (`void`), der nur im hintergrund beobachtet
/// - eingeschaltet wird er von der app-shell (`ref.watch`), also nur,
///   solange jemand angemeldet ist
/// - die eigentliche anzeige machen [showInAppHint] bzw. der
///   [NotificationService]
/// - einschränkung: ist die app ganz geschlossen, kommt nichts an
///   (dafür bräuchte es push über einen server)

/// schlüssel für den obersten [ScaffoldMessenger] der app.
/// - normalerweise braucht man für einen hinweis unten (snackbar) den
///   `context` eines screens
/// - dieser schlüssel erlaubt es auch code außerhalb eines screens, wie
///   diesem provider
/// - wird in `app.dart` an die `MaterialApp` übergeben
final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// ist die app gerade im vordergrund, also offen auf dem bildschirm?
/// - als funktion, weil sich das jederzeit ändern kann und erst im
///   moment der meldung gefragt wird
/// - `null` = zustand noch unbekannt (direkt nach dem start), zählt als offen
/// - in tests überschreibbar, um beide fälle zu prüfen
final isAppInForegroundProvider = Provider<bool Function()>(
  (ref) => () {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return lifecycle == null || lifecycle == AppLifecycleState.resumed;
  },
);

/// sucht aus [messages] die heraus, die gemeldet werden sollen:
/// - neu, d. h. ihre id ist noch nicht in [seenIds]
/// - und nicht von mir selbst ([myUid])
List<StatusMessageModel> findNewIncoming({
  required Set<String> seenIds,
  required List<StatusMessageModel> messages,
  required String myUid,
}) {
  return messages
      .where(
        (message) => !seenIds.contains(message.id) && message.userId != myUid,
      )
      .toList();
}

/// beobachtet die meldungen des nächsten termins und meldet neue.
///
/// ablauf bei jeder änderung der meldungen:
/// 1. erstes laden: alle vorhandenen meldungen nur merken, nicht melden
///    -> sonst käme nach jedem app-start eine flut alter hinweise
/// 2. danach: meldungen heraussuchen, die neu und nicht von mir sind
/// 3. alle aktuellen ids merken, damit nichts doppelt gemeldet wird
/// 4. die neuen melden, älteste zuerst (die liste ist neueste-zuerst
///    sortiert, darum `reversed`)
///
/// wechselt der termin oder der nutzer, startet der provider neu und
/// beginnt wieder bei schritt 1.
final statusNotificationsProvider = Provider<void>((ref) {
  final myUid = ref.watch(authStateProvider).value?.uid;
  final eventId = ref.watch(nextEventProvider).value?.id;
  if (myUid == null || eventId == null) return;

  final seenIds = <String>{};
  var isFirstLoad = true;

  // `ref.listen` statt `ref.watch`: reagieren, ohne neu zu starten
  // `fireImmediately`: auch für den stand, der beim start schon da ist
  ref.listen<AsyncValue<List<StatusMessageModel>>>(
    statusMessagesProvider(eventId),
    (_, next) {
      final messages = next.value;
      if (messages == null) return; // lädt noch oder fehler

      final newIncoming = isFirstLoad
          ? const <StatusMessageModel>[]
          : findNewIncoming(seenIds: seenIds, messages: messages, myUid: myUid);
      isFirstLoad = false;
      seenIds.addAll(messages.map((message) => message.id));

      for (final message in newIncoming.reversed) {
        _notify(ref, message);
      }
    },
    fireImmediately: true,
  );
});

/// zeigt eine meldung an, je nachdem, ob die app offen ist.
void _notify(Ref ref, StatusMessageModel message) {
  final isAppOpen = ref.read(isAppInForegroundProvider)();
  if (isAppOpen) {
    showInAppHint('${message.userName}: ${message.text}');
    return;
  }
  ref
      .read(notificationServiceProvider)
      .show(
        // id aus der meldungs-id -> jede meldung bekommt ihre eigene
        // benachrichtigung, mehrere ersetzen sich nicht gegenseitig
        id: message.id.hashCode,
        title: message.userName,
        body: message.text,
      );
}

/// zeigt unten in der app einen kurzen hinweis mit glocken-symbol.
/// - genutzt für neue statusmeldungen und das ergebnis der essensabstimmung
/// - `Builder` liefert einen `context` innerhalb der snackbar, um die
///   passende farbe aus dem farbschema zu holen
void showInAppHint(String text) {
  scaffoldMessengerKey.currentState?.showSnackBar(
    SnackBar(
      content: Builder(
        builder: (context) => Row(
          children: [
            Icon(
              Icons.notifications_active_outlined,
              color: Theme.of(context).colorScheme.onInverseSurface,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    ),
  );
}
