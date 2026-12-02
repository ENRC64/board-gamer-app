import '../../../core/models/event_model.dart';
import '../../../core/models/user_model.dart';

/// (Enrico) wer richtet den nächsten spieleabend aus?
/// - die gruppe trifft sich reihum bei einem mitglied zu hause
/// - diese datei legt fest, wer als nächstes dran ist
///   -> die last ist fair verteilt, niemand muss darüber verhandeln
/// - reine funktion: bekommt mitglieder und vergangene termine, rechnet nur,
///   liest und schreibt nichts in firestore
///   -> in tests ohne datenbank prüfbar, jedes gerät kommt zum selben ergebnis
/// - genutzt beim anlegen eines termins (`event_repository.dart`) und für
///   die anzeige „als nächstes lädt … ein“
///
/// regeln, in dieser reihenfolge:
/// 1. wer zuletzt gastgeber war, ist raus (außer er ist allein in der gruppe)
///    -> niemand muss zweimal hintereinander einladen
/// 2. wer am seltensten gastgeber war, ist zuerst dran
///    -> auf dauer lädt jede person ungefähr gleich oft ein
/// 3. gleichstand: wessen letzter einsatz am längsten her ist;
///    „noch nie“ zählt als am längsten her
///    -> neue mitglieder kommen schnell an die reihe
/// 4. gleichstand: wer sich früher registriert hat
///    -> wer länger dabei ist, kommt zuerst
/// 5. zuletzt die uid
///    -> das ergebnis ist immer eindeutig, auch bei völligem gleichstand
///
/// gibt `null` zurück, wenn es noch keine mitglieder gibt.
UserModel? calculateNextHost(
  List<UserModel> members,
  List<EventModel> pastEvents,
) {
  if (members.isEmpty) return null;

  // nur abgeschlossene abende zählen als einsatz
  // - ein laufender oder abgesagter termin war (noch) kein echter abend
  // - sortiert von alt nach neu, damit `.last` der letzte abend ist ->
  final completedEvents =
      pastEvents
          .where((event) => event.status == EventStatus.completed)
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));

  // liste je mitglied (schlüssel = uid): wie oft gastgeber, wann zuletzt
  // - die termine laufen von alt nach neu durch, also überschreibt ein
  //   späterer termin das datum eines früheren -> am ende steht der letzte
  final timesHosted = <String, int>{};
  final lastHostedOn = <String, DateTime>{};
  for (final event in completedEvents) {
    final countSoFar = timesHosted[event.hostId] ?? 0;
    timesHosted[event.hostId] = countSoFar + 1;
    lastHostedOn[event.hostId] = event.date;
  }

  final candidates = _withoutLastHost(members, completedEvents);

  // kandidaten nach den regeln 2–5 sortieren, der erste ist der gastgeber
  //
  // so funktioniert die vergleichsfunktion von `sort`:
  // - ergebnis negativ -> a kommt vor b
  // - ergebnis positiv -> b kommt vor a
  // - ergebnis 0 -> gleichstand, die nächste regel entscheidet
  final ranked = [...candidates]
    ..sort((a, b) {
      // regel 2: weniger einsätze zuerst
      final byTimesHosted = (timesHosted[a.uid] ?? 0).compareTo(
        timesHosted[b.uid] ?? 0,
      );
      if (byTimesHosted != 0) return byTimesHosted;

      // regel 3: länger her zuerst, „noch nie“ (kein datum) ganz vorne
      final byLastHosted = _compareDates(
        lastHostedOn[a.uid],
        lastHostedOn[b.uid],
        missingFirst: true,
      );
      if (byLastHosted != 0) return byLastHosted;

      // regel 4: früher registriert zuerst
      // - ohne registrierungsdatum ganz hinten (nur bei alten datensätzen)
      final byRegistration = _compareDates(
        a.createdAt,
        b.createdAt,
        missingFirst: false,
      );
      if (byRegistration != 0) return byRegistration;

      // regel 5: uid alphabetisch, damit es nie einen gleichstand gibt
      return a.uid.compareTo(b.uid);
    });

  return ranked.first;
}

/// regel 1: wer zuletzt gastgeber war, fällt raus.
/// - nur wenn mindestens zwei mitglieder da sind, sonst bliebe niemand übrig
/// - [completedEvents] muss von alt nach neu sortiert sein
List<UserModel> _withoutLastHost(
  List<UserModel> members,
  List<EventModel> completedEvents,
) {
  if (members.length < 2 || completedEvents.isEmpty) return members;
  final lastHostId = completedEvents.last.hostId;
  return members.where((member) => member.uid != lastHostId).toList();
}

/// vergleicht zwei daten, von denen eines oder beide fehlen (`null`) können.
/// - früheres datum zuerst
/// - [missingFirst] legt fest, ob ein fehlendes datum ganz vorne
///   (`true`) oder ganz hinten (`false`) landet
int _compareDates(DateTime? a, DateTime? b, {required bool missingFirst}) {
  if (a == null && b == null) return 0;
  if (a == null) return missingFirst ? -1 : 1;
  if (b == null) return missingFirst ? 1 : -1;
  return a.compareTo(b);
}
