import '../../../core/models/event_model.dart';
import '../../../core/utils/date_utils.dart';

/// Prüft, ob die Spieleabstimmung zum angegebenen Zeitpunkt offen ist.
bool isVotingOpen(EventModel event, DateTime now) =>
    event.status == EventStatus.planned && event.isVotingOpenAt(now);

/// Formatiert den Voting-Status samt Frist für die Anzeige.
String votingTitle(EventModel event, DateTime now) {
  final status = isVotingOpen(event, now) ? 'offen' : 'geschlossen';
  final deadline = event.votingDeadline;
  return deadline == null
      ? 'Voting ($status)'
      : 'Voting ($status - ${AppDate.dateTime(deadline)})';
}
