import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

/// (Enrico) benachrichtigungen auf dem handy anzeigen und einplanen.
/// - die gruppe soll mitbekommen, was passiert, ohne ständig in die app zu
///   schauen: z. b. „komme 15 min später“ oder „stimm noch fürs essen ab“
///
/// technisch:
/// - „lokal“ heißt: die app erzeugt die benachrichtigung selbst auf dem gerät
///   -> kein server nötig (das wäre push über firebase cloud messaging)
///   -> dafür klappt sofortiges anzeigen nur, solange die app läuft
/// - zwei arten:
///   - [show]: sofort anzeigen, z. b. bei einer neuen statusmeldung
///   - [schedule]: an android übergeben, das sie später zur gewünschten zeit
///     anzeigt -> klappt auch, wenn die app dann geschlossen ist
///     (erinnerungen an die essensabstimmung)
/// - `abstract class` = nur die schnittstelle, ohne umsetzung
///   -> die app nutzt [LocalNotificationService]
///   -> tests nutzen eine attrappe, die sich nur merkt, was passiert wäre
abstract class NotificationService {
  /// einmal beim app-start aufrufen, bevor etwas angezeigt wird.
  Future<void> init();

  /// zeigt sofort eine benachrichtigung an.
  /// - [id]: gleiche id ersetzt eine noch sichtbare benachrichtigung
  Future<void> show({
    required int id,
    required String title,
    required String body,
  });

  /// plant eine benachrichtigung für den zeitpunkt [at].
  /// - eine schon geplante mit derselben [id] wird ersetzt
  ///   -> beim verschieben eines termins entsteht keine doppelte erinnerung
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
  });

  /// löscht eine geplante benachrichtigung, falls es sie gibt.
  /// - z. b. wenn jemand abgestimmt hat und die erinnerung überflüssig ist
  Future<void> cancel(int id);
}

/// echte umsetzung mit dem paket `flutter_local_notifications`.
class LocalNotificationService implements NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();

  // kanäle (android): jede art von benachrichtigung bekommt einen eigenen
  // - nutzer können sie in den android-einstellungen einzeln abschalten,
  //   z. b. statusmeldungen aus, erinnerungen an
  // - `Importance.high` -> erscheint oben als banner, nicht nur als symbol

  static const _statusMessagesDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'status_messages',
      'Statusmeldungen',
      channelDescription: 'Quick-Status der anderen Mitspieler:innen',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  static const _remindersDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      'Erinnerungen',
      channelDescription: 'Erinnerungen an Abstimmungen und Fristen',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  @override
  Future<void> init() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        // symbol in der benachrichtigung = app-icon
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );

    // ab android 13 muss der nutzer benachrichtigungen einmal erlauben
    // - der dialog erscheint nur beim ersten mal
    // - auf ios liefert `resolve…` null, das `?.` überspringt den aufruf
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.requestNotificationsPermission();
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
  }) {
    return _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: _statusMessagesDetails,
    );
  }

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
  }) {
    return _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      // zeitpunkt mit zeitzone (in main.dart auf europe/berlin gesetzt)
      // -> sommer- und winterzeit werden richtig berücksichtigt
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      notificationDetails: _remindersDetails,
      // „ungefähr pünktlich, auch im energiesparmodus“
      // - android darf die erinnerung um einige minuten verschieben
      // - dafür braucht die app keine extra-erlaubnis für exakte wecker
      // - bei einer erinnerung 24 h vor der frist sind ein paar minuten egal
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);
}

/// zugriff auf den benachrichtigungs-dienst für die ganze app.
/// - hat absichtlich keinen eigenen wert: `init()` ist asynchron und muss
///   vor dem app-start fertig sein
/// - darum wird er in `main.dart` mit einem fertig gestarteten
///   [LocalNotificationService] überschrieben, in tests mit einer attrappe
/// - vergisst man das, gibt es sofort einen klaren fehler
final notificationServiceProvider = Provider<NotificationService>(
  (ref) => throw UnimplementedError('in main.dart überschreiben'),
);
