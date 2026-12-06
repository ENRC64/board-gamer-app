import 'package:board_gamer_app/core/models/event_model.dart';
import 'package:board_gamer_app/core/models/food_vote_model.dart';
import 'package:board_gamer_app/features/event/data/event_failure.dart';
import 'package:board_gamer_app/features/food/data/food_vote_repository.dart';
import 'package:board_gamer_app/features/food/domain/food_voting.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 30, 12);
  final deadline = DateTime(2026, 12, 2, 19);

  EventModel event({
    EventStatus status = EventStatus.planned,
    DateTime? foodDeadline,
  }) => EventModel(
    id: 'e1',
    date: DateTime(2026, 12, 4, 19),
    hostId: 'anna',
    hostName: 'Anna',
    address: 'Weg 1',
    status: status,
    foodVotingDeadline: foodDeadline,
  );

  group('FoodVoting.isOpen', () {
    test('offen vor der Frist', () {
      expect(FoodVoting.isOpen(event(foodDeadline: deadline), now), isTrue);
    });

    test('geschlossen ab der Frist', () {
      expect(
        FoodVoting.isOpen(event(foodDeadline: deadline), deadline),
        isFalse,
      );
    });

    test('geschlossen, sobald der Abend läuft', () {
      final running = event(status: EventStatus.active, foodDeadline: deadline);
      expect(FoodVoting.isOpen(running, now), isFalse);
    });

    test('ohne Frist offen, solange der Termin geplant ist', () {
      expect(FoodVoting.isOpen(event(), now), isTrue);
    });
  });

  group('FoodVoting.countVotes', () {
    FoodVoteModel vote(String user, String category) =>
        FoodVoteModel(userId: user, category: category);

    test('meiste Stimmen zuerst, Richtungen ohne Stimme fehlen', () {
      final counts = FoodVoting.countVotes([
        vote('a', 'Italienisch'),
        vote('b', 'Burger'),
        vote('c', 'Burger'),
      ]);
      expect([for (final c in counts) c.category], ['Burger', 'Italienisch']);
      expect([for (final c in counts) c.votes], [2, 1]);
    });

    test('Gleichstand: Reihenfolge wie in der festen Liste', () {
      final counts = FoodVoting.countVotes([
        vote('a', 'Burger'),
        vote('b', 'Griechisch'),
      ]);
      expect([for (final c in counts) c.category], ['Griechisch', 'Burger']);
    });

    test('unbekannte Richtung zählt nicht, keine Stimmen -> leere Liste', () {
      expect(FoodVoting.countVotes([vote('a', 'Fischbrötchen')]), isEmpty);
      expect(FoodVoting.countVotes([]), isEmpty);
    });
  });

  group('FoodVoting.leadingCategories', () {
    FoodVoteModel vote(String user, String category) =>
        FoodVoteModel(userId: user, category: category);

    test('klare Mehrheit: genau eine Richtung', () {
      final leading = FoodVoting.leadingCategories([
        vote('a', 'Burger'),
        vote('b', 'Burger'),
        vote('c', 'Indisch'),
      ]);
      expect(leading, ['Burger']);
    });

    test('Gleichstand: alle Richtungen mit den meisten Stimmen', () {
      final leading = FoodVoting.leadingCategories([
        vote('a', 'Burger'),
        vote('b', 'Indisch'),
        vote('c', 'Burger'),
        vote('d', 'Indisch'),
        vote('e', 'Italienisch'),
      ]);
      expect(leading, ['Indisch', 'Burger']);
    });

    test('keine Stimmen: leere Liste', () {
      expect(FoodVoting.leadingCategories([]), isEmpty);
    });
  });

  group('FoodVoteRepository', () {
    late FakeFirebaseFirestore db;
    late FoodVoteRepository repository;

    Future<void> saveEvent({String status = 'planned'}) async {
      await db.collection('events').doc('e1').set({
        'date': Timestamp.fromDate(DateTime(2026, 12, 4, 19)),
        'hostId': 'anna',
        'hostName': 'Anna',
        'address': 'Weg 1',
        'status': status,
        'foodVotingDeadline': Timestamp.fromDate(deadline),
      });
    }

    setUp(() {
      db = FakeFirebaseFirestore();
      repository = FoodVoteRepository(db, clock: () => now);
    });

    test('speichert die Stimme unter der eigenen uid', () async {
      await saveEvent();
      await repository.castVote(
        eventId: 'e1',
        userId: 'ben',
        category: 'Italienisch',
      );

      final votes = await repository.watchVotes('e1').first;
      expect(votes.single.userId, 'ben');
      expect(votes.single.category, 'Italienisch');
    });

    test(
      'erneutes Wählen ändert die Stimme statt eine zweite anzulegen',
      () async {
        await saveEvent();
        await repository.castVote(
          eventId: 'e1',
          userId: 'ben',
          category: 'Italienisch',
        );
        await repository.castVote(
          eventId: 'e1',
          userId: 'ben',
          category: 'Asiatisch',
        );

        final votes = await repository.watchVotes('e1').first;
        expect(votes, hasLength(1));
        expect(votes.single.category, 'Asiatisch');
      },
    );

    test('unbekannte Richtung wird abgelehnt', () async {
      await saveEvent();
      expect(
        () => repository.castVote(
          eventId: 'e1',
          userId: 'ben',
          category: 'Fischbrötchen',
        ),
        throwsA(isA<EventFailure>()),
      );
    });

    test('nach der Frist kann nicht mehr gewählt werden', () async {
      await saveEvent();
      final late = FoodVoteRepository(db, clock: () => deadline);
      expect(
        () => late.castVote(eventId: 'e1', userId: 'ben', category: 'Burger'),
        throwsA(isA<EventFailure>()),
      );
    });

    test('abgesagter Termin: keine Stimme möglich', () async {
      await saveEvent(status: 'cancelled');
      expect(
        () => repository.castVote(
          eventId: 'e1',
          userId: 'ben',
          category: 'Burger',
        ),
        throwsA(isA<EventFailure>()),
      );
    });

    Future<String?> savedResult() async {
      final event = await db.collection('events').doc('e1').get();
      return event.data()?['selectedFoodCategory'] as String?;
    }

    test('nach der Frist wird das Ergebnis gespeichert', () async {
      await saveEvent();
      final afterDeadline = FoodVoteRepository(db, clock: () => deadline);
      await afterDeadline.saveResult(eventId: 'e1', category: 'Burger');
      expect(await savedResult(), 'Burger');
    });

    test('vor der Frist wird kein Ergebnis gespeichert', () async {
      await saveEvent();
      expect(
        () => repository.saveResult(eventId: 'e1', category: 'Burger'),
        throwsA(isA<EventFailure>()),
      );
    });

    test('ein vorhandenes Ergebnis wird nicht überschrieben', () async {
      await saveEvent();
      final afterDeadline = FoodVoteRepository(db, clock: () => deadline);
      await afterDeadline.saveResult(eventId: 'e1', category: 'Burger');
      await afterDeadline.saveResult(eventId: 'e1', category: 'Indisch');
      expect(await savedResult(), 'Burger');
    });
  });
}
