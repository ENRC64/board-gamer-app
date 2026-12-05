import 'package:board_gamer_app/core/models/event_model.dart';
import 'package:board_gamer_app/features/event/data/event_failure.dart';
import 'package:board_gamer_app/features/event/data/rating_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 20, 12);
  late FakeFirebaseFirestore db;
  late RatingRepository repo;

  EventModel event({EventStatus status = EventStatus.completed}) => EventModel(
    id: 'e1',
    date: DateTime(2026, 11, 13, 19),
    hostId: 'anna',
    hostName: 'ANNA',
    address: 'Weg 1',
    status: status,
  );

  Matcher failure(String text) => throwsA(
    isA<EventFailure>().having((f) => f.message, 'message', contains(text)),
  );

  Future<void> submit({
    EventModel? e,
    String reviewer = 'ben',
    int host = 4,
    int food = 5,
    int evening = 3,
  }) => repo.submitRating(
    event: e ?? event(),
    reviewerId: reviewer,
    hostRating: host,
    foodRating: food,
    eveningRating: evening,
  );

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = RatingRepository(db, clock: () => now);
  });

  test('speichert unter events/{id}/ratings/{userId}', () async {
    await submit();
    final doc = await db.doc('events/e1/ratings/ben').get();
    expect(doc.data()!['hostRating'], 4);
    expect(doc.data()!['foodRating'], 5);
    expect(doc.data()!['eveningRating'], 3);
    expect(doc.data()!['reviewerId'], 'ben');
  });

  test('watchHasRated wechselt nach dem Bewerten auf true', () async {
    expect(await repo.watchHasRated('e1', 'ben').first, isFalse);
    await submit();
    expect(await repo.watchHasRated('e1', 'ben').first, isTrue);
    expect(await repo.watchHasRated('e1', 'cara').first, isFalse);
  });

  test('verweigert Werte außerhalb von 1 bis 5', () {
    expect(submit(host: 0), failure('1 bis 5'));
    expect(submit(food: 6), failure('1 bis 5'));
  });

  test('verweigert Gastgeber, offene Termine und doppeltes Bewerten', () async {
    expect(submit(reviewer: 'anna'), failure('eigenen Abend'));
    expect(
      submit(e: event(status: EventStatus.planned)),
      failure('abgeschlossen'),
    );
    await submit();
    expect(submit(), failure('schon bewertet'));
  });
}
