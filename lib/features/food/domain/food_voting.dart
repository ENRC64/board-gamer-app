import '../../../core/models/event_model.dart';

/// (Enrico) regeln der essensabstimmung: wann darf man noch wählen?
/// - jedes mitglied wählt eine lieblingsrichtung und kann sie bis zur
///   frist ändern
/// - nach der frist steht das ergebnis fest, dann wird nicht mehr gewählt
///
/// technisch:
/// - nur reine funktionen: sie bekommen „jetzt“ als parameter und rechnen
///   nur -> kein firestore, keine uhr, in tests mit festen zeiten prüfbar
/// - `abstract final class`: nur ein behälter für zusammengehörige regeln
abstract final class FoodVoting {
  /// ist die abstimmung zum zeitpunkt [now] noch offen?
  /// - nur solange der termin geplant ist
  ///   -> läuft der abend schon, ist das essen längst bestellt
  /// - und nur vor der frist
  /// - ohne frist (alte termine) bleibt sie offen, bis der abend beginnt
  static bool isOpen(EventModel event, DateTime now) {
    final isStillPlanned = event.status == EventStatus.planned;
    final deadline = event.foodVotingDeadline;
    final isBeforeDeadline = deadline == null || now.isBefore(deadline);
    return isStillPlanned && isBeforeDeadline;
  }
}
