import 'package:board_gamer_app/core/models/event_model.dart';
import 'package:board_gamer_app/core/models/rating_summary_model.dart';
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

  test('schreibt die Zusammenfassung mit jeder Bewertung fort', () async {
    expect(await repo.watchRatingSummary('e1').first, RatingSummaryModel.empty);
    await submit();
    await submit(reviewer: 'cara', host: 2, food: 1, evening: 5);

    final doc = await db.doc('events/e1/ratingSummary/summary').get();
    expect(doc.data()!['count'], 2);
    expect(doc.data()!['hostSum'], 6);
    expect(doc.data()!['foodSum'], 6);
    expect(doc.data()!['eveningSum'], 8);
    expect(
      await repo.watchRatingSummary('e1').first,
      const RatingSummaryModel(count: 2, hostSum: 6, foodSum: 6, eveningSum: 8),
    );
  });

  test('doppeltes Bewerten ändert die Zusammenfassung nicht', () async {
    await submit();
    await expectLater(submit(), failure('schon bewertet'));
    final doc = await db.doc('events/e1/ratingSummary/summary').get();
    expect(doc.data()!['count'], 1);
  });

  group('RatingSummaryModel', () {
    test('Durchschnitte und Format mit Komma auf eine Stelle', () {
      const s = RatingSummaryModel(
        count: 3,
        hostSum: 13,
        foodSum: 14,
        eveningSum: 12,
      );
      expect(RatingSummaryModel.format(s.hostAverage), '4,3');
      expect(RatingSummaryModel.format(s.foodAverage), '4,7');
      expect(RatingSummaryModel.format(s.eveningAverage), '4,0');
      // (13 + 14 + 12) / 9 = 4,33…
      expect(RatingSummaryModel.format(s.overallAverage), '4,3');
    });

    test('ohne Bewertungen kein Durchschnitt, Anzeige „–“', () {
      const s = RatingSummaryModel.empty;
      expect(s.hostAverage, isNull);
      expect(s.overallAverage, isNull);
      expect(RatingSummaryModel.format(s.overallAverage), '–');
    });
  });
}
