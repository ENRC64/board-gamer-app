import '../../../core/models/event_model.dart';

/// (Enrico) wann endet die essensabstimmung, und wann wird an sie erinnert?
/// - vor jedem spieleabend stimmt die gruppe ab, welche essensrichtung
///   bestellt wird (z. b. italienisch, asiatisch)
/// - die abstimmung braucht eine frist, damit der gastgeber rechtzeitig
///   weiß, wo er bestellen soll
/// - wer noch nicht abgestimmt hat, bekommt vorher eine erinnerung
///
/// technisch:
/// - nur reine funktionen: sie bekommen „jetzt“ als parameter und rechnen nur
///   -> kein firestore, keine uhr, keine benachrichtigung
///   -> in tests mit festen zeiten prüfbar
/// - das eigentliche einplanen der benachrichtigungen macht
///   `food_reminders.dart` mit den zeiten von hier
/// - `abstract final class`: nur ein behälter für zusammengehörige regeln,
///   davon wird nie ein objekt erzeugt
abstract final class FoodReminderRules {
  /// frist im normalfall: 48 stunden vor dem termin
  /// - genug zeit, damit alle abstimmen können
  /// - und der gastgeber danach noch einen lieferdienst aussuchen kann
  static const deadlineBeforeEvent = Duration(hours: 48);

  /// erinnerung: 24 stunden vor der frist
  /// - ein tag reicht, um noch abzustimmen
  /// - kommt nicht so früh, dass man sie wieder vergisst
  static const reminderBeforeDeadline = Duration(hours: 24);

  /// frist für einen termin am [eventDate].
  /// - normalfall: 48 stunden vorher
  /// - termin kurzfristig angesetzt (weniger als 48 stunden im voraus):
  ///   frist liegt genau in der mitte zwischen jetzt und termin
  ///   -> eine frist in der vergangenheit wäre sinnlos
  ///   -> so bleibt trotzdem zeit zum abstimmen und zum bestellen
  ///
  /// beispiel: jetzt 10 uhr, termin heute 20 uhr -> frist 15 uhr
  static DateTime defaultDeadline(DateTime eventDate, DateTime now) {
    final regularDeadline = eventDate.subtract(deadlineBeforeEvent);
    if (regularDeadline.isAfter(now)) return regularDeadline;

    // `~/` teilt ganzzahlig, hier: die zeitspanne bis zum termin halbiert
    final halfTimeUntilEvent = eventDate.difference(now) ~/ 2;
    return now.add(halfTimeUntilEvent);
  }

  /// wann soll ein mitglied an die abstimmung erinnert werden?
  /// - 24 stunden vor der frist
  ///
  /// `null` heißt: keine erinnerung, weil …
  /// - der termin nicht mehr geplant ist (läuft schon oder ist vorbei)
  /// - es keine frist gibt
  /// - das mitglied schon abgestimmt hat -> erinnerung wäre nur störend
  /// - der zeitpunkt schon vorbei ist -> nachträglich erinnern bringt nichts
  static DateTime? voterReminderTime({
    required EventModel event,
    required bool hasVoted,
    required DateTime now,
  }) {
    final deadline = event.foodVotingDeadline;
    final isStillPlanned = event.status == EventStatus.planned;
    if (!isStillPlanned || deadline == null || hasVoted) return null;

    final reminderTime = deadline.subtract(reminderBeforeDeadline);
    final isStillAhead = reminderTime.isAfter(now);
    return isStillAhead ? reminderTime : null;
  }

  /// wann erfährt der gastgeber, dass die abstimmung beendet ist?
  /// - genau zur frist: ab dann steht das ergebnis fest und er kann bestellen
  ///
  /// `null` heißt: keine benachrichtigung, weil …
  /// - die person mit [myUid] nicht der gastgeber ist -> betrifft sie nicht
  /// - der termin nicht mehr geplant ist
  /// - es keine frist gibt
  /// - die frist schon vorbei ist
  static DateTime? hostResultTime({
    required EventModel event,
    required String myUid,
    required DateTime now,
  }) {
    final deadline = event.foodVotingDeadline;
    final isHost = event.hostId == myUid;
    final isStillPlanned = event.status == EventStatus.planned;
    if (!isHost || !isStillPlanned || deadline == null) return null;

    final isStillAhead = deadline.isAfter(now);
    return isStillAhead ? deadline : null;
  }
}
