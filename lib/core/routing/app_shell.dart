import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/food/data/food_result_sync.dart';
import '../../features/notifications/food_reminders.dart';
import '../../features/notifications/status_notifications.dart';

/// (Enrico) grundgerüst der app nach der anmeldung: leiste unten mit den
/// vier bereichen termin, spiele, essen und profil.
/// - darüber wird jeweils der screen des gewählten bereichs angezeigt
/// - jeder bereich behält seinen zustand beim wechseln (z. b. die
///   scroll-position), weil go_router für jeden einen eigenen stapel führt
///
/// zusätzlich schaltet die shell die benachrichtigungen ein:
/// - die shell ist genau so lange sichtbar, wie jemand angemeldet ist
///   -> der richtige ort für alles, was nur für angemeldete nutzer läuft
///   -> nach dem abmelden verschwindet die shell, und die benachrichtigungen
///      hören von selbst auf
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  /// von go_router geliefert: kennt den aktiven bereich und zeigt dessen
  /// screen an.
  final StatefulNavigationShell navigationShell;

  /// die vier einträge der leiste, in derselben reihenfolge wie die bereiche
  /// in `app_router.dart`.
  /// - `icon` = nicht ausgewählt (umriss), `selectedIcon` = ausgewählt (gefüllt)
  static const _destinations = [
    NavigationDestination(
      icon: Icon(Icons.event_outlined),
      selectedIcon: Icon(Icons.event),
      label: 'Termin',
    ),
    NavigationDestination(
      icon: Icon(Icons.extension_outlined),
      selectedIcon: Icon(Icons.extension),
      label: 'Spiele',
    ),
    NavigationDestination(
      icon: Icon(Icons.restaurant_outlined),
      selectedIcon: Icon(Icons.restaurant),
      label: 'Essen',
    ),
    NavigationDestination(
      icon: Icon(Icons.person_outline),
      selectedIcon: Icon(Icons.person),
      label: 'Profil',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // hintergrund-aufgaben einschalten
    // - diese provider liefern keinen wert (`void`), sie beobachten nur
    //   termine und meldungen und lösen benachrichtigungen aus bzw. tragen
    //   das essensergebnis ein
    // - riverpod startet einen provider erst, wenn jemand ihn beobachtet,
    //   und stoppt ihn, wenn niemand mehr zuschaut
    //   -> `ref.watch` hier ist also der „einschalter“, solange die shell lebt
    ref.watch(statusNotificationsProvider); // neue statusmeldungen
    ref.watch(foodReminderSyncProvider); // erinnerung an die essensabstimmung
    ref.watch(foodResultNotifierProvider); // essensergebnis an den gastgeber
    ref.watch(foodResultSyncProvider); // ergebnis nach der frist eintragen

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: _openTab,
        destinations: _destinations,
      ),
    );
  }

  /// wechselt in den bereich an position [index].
  /// - tippt man auf den bereich, in dem man schon ist, geht es zurück an
  ///   dessen startseite (so kennt man es aus anderen apps)
  void _openTab(int index) {
    final isAlreadyOpen = index == navigationShell.currentIndex;
    navigationShell.goBranch(index, initialLocation: isAlreadyOpen);
  }
}
