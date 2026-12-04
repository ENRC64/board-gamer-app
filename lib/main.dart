import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'app.dart';
import 'features/notifications/notification_service.dart';
import 'firebase_options.dart';

/// (Enrico) startpunkt der app: hier beginnt alles, wenn man sie öffnet.
/// - erst wird alles vorbereitet, was die app von anfang an braucht
/// - danach wird die oberfläche gestartet ([runApp])
///
/// technisch:
/// - `main` ist in jedem dart-programm die erste funktion, die läuft
/// - `async` + `await`: jeder vorbereitungsschritt muss fertig sein, bevor
///   der nächste beginnt -> die app startet erst, wenn alles bereit ist
/// - `as tz` / `as tz_data`: kurzer name für ein paket, damit klar ist,
///   woher eine funktion kommt
Future<void> main() async {
  // flutter selbst bereit machen; nötig, bevor vor `runApp` mit dem
  // gerät gesprochen wird (firebase, benachrichtigungen)
  WidgetsFlutterBinding.ensureInitialized();

  // verbindung zum firebase-projekt herstellen
  // - die zugangsdaten je plattform stehen in `firebase_options.dart`
  //   (automatisch erzeugt)
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // deutsche monats- und wochentagsnamen für datumsanzeigen laden
  // -> sonst stünde dort „friday, december 4“
  await initializeDateFormatting('de_DE');

  // zeitzonen-daten laden und auf deutschland stellen
  // - geplante erinnerungen rechnen damit
  // -> sommer- und winterzeit werden richtig berücksichtigt
  tz_data.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Europe/Berlin'));

  // lokale benachrichtigungen vorbereiten
  // - fragt ab android 13 einmalig nach der erlaubnis
  final notifications = LocalNotificationService();
  await notifications.init();

  // oberfläche starten
  // - `ProviderScope` = behälter für alle riverpod-provider der app,
  //   muss ganz außen stehen
  // - `overrides`: der benachrichtigungs-dienst ist hier schon fertig
  //   gestartet und wird so an die ganze app weitergereicht
  //   (tests geben an derselben stelle eine attrappe hinein)
  runApp(
    ProviderScope(
      overrides: [notificationServiceProvider.overrideWithValue(notifications)],
      child: const BoardGamerApp(),
    ),
  );
}
