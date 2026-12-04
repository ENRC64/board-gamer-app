import 'package:board_gamer_app/core/models/event_model.dart';
import 'package:board_gamer_app/features/event/domain/event_utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('de_DE'));

  const hostId = 'anna';
  final now = DateTime(2026, 11, 20, 12);

  EventModel event({
    EventStatus status = EventStatus.planned,
    DateTime? deadline,
  }) => EventModel(
    id: 'event-1',
    date: DateTime(2026, 12, 4, 19),
    hostId: hostId,
    hostName: 'Anna',
    address: 'Weg 1',
    status: status,
    votingDeadline: deadline,
  );

  test('Voting-Titel deckt Frist- und Statusvarianten ab', () {
    expect(votingTitle(event(), now), 'Voting (offen)');
    expect(
      votingTitle(event(deadline: DateTime(2026, 12, 14, 19, 45)), now),
      'Voting (offen - 14.12.2026 19:45)',
    );
    expect(
      votingTitle(event(deadline: DateTime(2026, 11, 20, 12)), now),
      'Voting (geschlossen - 20.11.2026 12:00)',
    );
    expect(
      votingTitle(event(status: EventStatus.active), now),
      'Voting (geschlossen)',
    );
  });

  test(
    'Voting ist zur Deadline geschlossen und bei anderem Status geschlossen',
    () {
      expect(
        isVotingOpen(event(deadline: DateTime(2026, 11, 20, 12)), now),
        isFalse,
      );
      expect(isVotingOpen(event(status: EventStatus.active), now), isFalse);
    },
  );
}
