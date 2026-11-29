// Tests für die Zuordnung Spiel ↔ Termin (US-04, Phase 1): Repository-Regeln,
// Sperren am Spielvorschlag, Zuordnungsdialog und Anzeige im Termin-Screen.
import 'package:board_gamer_app/features/event/data/event_failure.dart';
import 'package:board_gamer_app/features/event/data/event_repository.dart';
import 'package:board_gamer_app/features/games/data/event_game_link_repository.dart';
import 'package:board_gamer_app/features/games/data/game_suggestion_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  late FakeFirebaseFirestore db;
  late EventGameLinkRepository links;
  late GameSuggestionRepository suggestions;

  Matcher failure(String text) => throwsA(
    isA<EventFailure>().having((f) => f.message, 'message', contains(text)),
  );

  Future<String> addEvent(DateTime date, {String status = 'planned'}) async {
    final doc = await db.collection('events').add({
      'date': Timestamp.fromDate(date),
      'hostId': 'anna',
      'hostName': 'ANNA',
      'address': 'Weg 1',
      'status': status,
    });
    return doc.id;
  }

  Future<String> addGame(String userId, String title) async {
    final doc = await db.collection('gameSuggestions').add({
      'title': title,
      'description': 'Beschreibung zu $title',
      'minPlayers': 2,
      'maxPlayers': 4,
      'userId': userId,
      'createdAt': Timestamp.fromDate(DateTime(2026, 11, 20, 10)),
    });
    return doc.id;
  }

  DocumentReference<Map<String, dynamic>> linkRef(
    String eventId,
    String suggestionId,
  ) => db
      .collection('events')
      .doc(eventId)
      .collection('assignedGameSuggestions')
      .doc(suggestionId);

  Future<Map<String, dynamic>> suggestionData(String id) async =>
      (await db.collection('gameSuggestions').doc(id).get()).data()!;

  Future<Map<String, dynamic>?> usageData(String id) async =>
      (await db.collection('gameSuggestionUsage').doc(id).get()).data();

  setUp(() async {
    db = FakeFirebaseFirestore();
    links = EventGameLinkRepository(db);
    suggestions = GameSuggestionRepository(db);
    for (final (uid, day) in [('anna', 1), ('ben', 2)]) {
      await db.collection('users').doc(uid).set({
        'displayName': uid.toUpperCase(),
        'email': '$uid@x.de',
        'address': 'Weg 1',
        'createdAt': Timestamp.fromDate(DateTime(2026, 11, day)),
      });
    }
  });

  group('Repository', () {
    test('fremdes Spiel zuordnen; Link und Usage-Zähler entstehen', () async {
      final event = await addEvent(DateTime(2026, 12, 4, 19));
      final game = await addGame('anna', 'Catan');
      await links.link(eventId: event, suggestionId: game, userId: 'ben');

      final link = await linkRef(event, game).get();
      expect(link.data()!['suggestionId'], game);
      expect(link.data()!['assignedByUserId'], 'ben');
      expect((await usageData(game))!['assignedEventCount'], 1);
      expect((await suggestionData(game)).containsKey('linkedEvents'), isFalse);
    });

    test('Duplikat pro Termin/Spiel-Paar wird abgelehnt', () async {
      final event = await addEvent(DateTime(2026, 12, 4, 19));
      final game = await addGame('anna', 'Catan');
      await links.link(eventId: event, suggestionId: game, userId: 'ben');
      expect(
        links.link(eventId: event, suggestionId: game, userId: 'anna'),
        failure('schon zugeordnet'),
      );
      expect(
        (await db
                .collection('events')
                .doc(event)
                .collection('assignedGameSuggestions')
                .get())
            .docs,
        hasLength(1),
      );
      expect((await usageData(game))!['assignedEventCount'], 1);
    });

    test(
      'dasselbe Spiel kann einem zweiten Termin zugeordnet werden',
      () async {
        final first = await addEvent(DateTime(2026, 12, 4, 19));
        final second = await addEvent(DateTime(2026, 12, 18, 19));
        final game = await addGame('anna', 'Catan');
        await links.link(eventId: first, suggestionId: game, userId: 'ben');
        await links.link(eventId: second, suggestionId: game, userId: 'anna');
        expect((await usageData(game))!['assignedEventCount'], 2);
      },
    );

    test('nicht geplante Termine: weder zuordnen noch entfernen', () async {
      final active = await addEvent(DateTime(2026, 12, 4), status: 'active');
      final game = await addGame('anna', 'Catan');
      expect(
        links.link(eventId: active, suggestionId: game, userId: 'ben'),
        failure('geplanten Terminen'),
      );

      final planned = await addEvent(DateTime(2026, 12, 18, 19));
      await links.link(eventId: planned, suggestionId: game, userId: 'ben');
      await db.collection('events').doc(planned).update({
        'status': 'cancelled',
      });
      expect(
        links.unlink(eventId: planned, suggestionId: game, userId: 'ben'),
        failure('geplanten Terminen'),
      );
    });

    test(
      'nur der zuordnende User kann entfernen; Usage sinkt, Spiel bleibt',
      () async {
        final event = await addEvent(DateTime(2026, 12, 4, 19));
        final game = await addGame('anna', 'Catan');
        await links.link(eventId: event, suggestionId: game, userId: 'ben');
        expect(
          links.unlink(eventId: event, suggestionId: game, userId: 'anna'),
          failure('zugeordnet hat'),
        );

        await links.unlink(eventId: event, suggestionId: game, userId: 'ben');
        expect((await linkRef(event, game).get()).exists, isFalse);
        expect((await usageData(game))!['assignedEventCount'], 0);
        expect((await suggestionData(game))['title'], 'Catan');
      },
    );

    test('zugeordnetes Spiel: Löschen gesperrt, Titel gesperrt', () async {
      final event = await addEvent(DateTime(2026, 12, 4, 19));
      final game = await addGame('anna', 'Catan');
      await links.link(eventId: event, suggestionId: game, userId: 'ben');

      expect(
        suggestions.delete(suggestionId: game, userId: 'anna'),
        failure('zugeordnet'),
      );
      expect(
        suggestions.update(
          suggestionId: game,
          userId: 'anna',
          title: 'Neu',
          description: 'Beschreibung zu Catan',
          minPlayers: 2,
          maxPlayers: 4,
        ),
        failure('nicht geändert werden'),
      );
      expect(
        suggestions.update(
          suggestionId: game,
          userId: 'anna',
          title: 'Catan',
          description: 'Andere Beschreibung',
          minPlayers: 2,
          maxPlayers: 4,
        ),
        failure('nicht geändert werden'),
      );
    });

    test('zugeordnetes Spiel: Spielerzahl änderbar, Bereich geprüft', () async {
      final event = await addEvent(DateTime(2026, 12, 4, 19));
      final game = await addGame('anna', 'Catan');
      await links.link(eventId: event, suggestionId: game, userId: 'ben');

      await suggestions.update(
        suggestionId: game,
        userId: 'anna',
        title: 'Catan',
        description: 'Beschreibung zu Catan',
        minPlayers: 3,
        maxPlayers: 6,
      );
      final data = await suggestionData(game);
      expect(data['minPlayers'], 3);
      expect(data['maxPlayers'], 6);
      expect((await usageData(game))!['assignedEventCount'], 1);

      expect(
        suggestions.update(
          suggestionId: game,
          userId: 'anna',
          title: 'Catan',
          description: 'Beschreibung zu Catan',
          minPlayers: 5,
          maxPlayers: 3,
        ),
        throwsA(isA<EventFailure>()),
      );
    });

    test('nach Entfernen der Zuordnung ist Löschen wieder möglich', () async {
      final event = await addEvent(DateTime(2026, 12, 4, 19));
      final game = await addGame('anna', 'Catan');
      await links.link(eventId: event, suggestionId: game, userId: 'ben');
      await links.unlink(eventId: event, suggestionId: game, userId: 'ben');
      await suggestions.delete(suggestionId: game, userId: 'anna');
      expect((await db.collection('gameSuggestions').get()).docs, isEmpty);
    });

    test(
      'Termin absagen behält Zuordnung und Usage-Zähler als Historie',
      () async {
        final event = await addEvent(DateTime(2026, 12, 4, 19));
        final game = await addGame('ben', 'Catan');
        await links.link(eventId: event, suggestionId: game, userId: 'ben');

        await EventRepository(
          db,
          clock: () => DateTime(2026, 11, 20, 12),
        ).cancelEvent(eventId: event, currentUserId: 'anna');

        expect(
          (await db.collection('events').doc(event).get()).data()!['status'],
          'cancelled',
        );
        expect((await linkRef(event, game).get()).exists, isTrue);
        expect((await usageData(game))!['assignedEventCount'], 1);
        expect(
          links.unlink(eventId: event, suggestionId: game, userId: 'ben'),
          failure('geplanten Terminen'),
        );
        expect(
          suggestions.delete(suggestionId: game, userId: 'ben'),
          failure('zugeordnet'),
        );
      },
    );
  });

  group('Oberfläche', () {
    Future<void> openAs(WidgetTester tester, String uid) => pumpApp(
      tester,
      auth: MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: uid, email: '$uid@x.de', displayName: uid),
      ),
      firestore: db,
    );

    testWidgets('Dialog: Termine nach Datum, Zuordnen und Fremdschutz', (
      tester,
    ) async {
      final later = await addEvent(DateTime(2026, 12, 18, 19));
      final earlier = await addEvent(DateTime(2026, 12, 4, 19));
      final game = await addGame('anna', 'Catan');
      await links.link(eventId: later, suggestionId: game, userId: 'anna');

      await openAs(tester, 'ben');
      await tester.tap(find.text('Spiele').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('proposeSuggestion-$game')));
      await tester.pumpAndSettle();

      final earlierY = tester
          .getTopLeft(find.byKey(Key('linkEvent-$earlier')))
          .dy;
      final laterY = tester.getTopLeft(find.byKey(Key('linkEvent-$later'))).dy;
      expect(earlierY, lessThan(laterY));

      // Fremde Zuordnung: angehakt, nicht entfernbar, mit Erklärung.
      final foreign = tester.widget<CheckboxListTile>(
        find.byKey(Key('linkEvent-$later')),
      );
      expect(foreign.value, isTrue);
      expect(foreign.onChanged, isNull);
      expect(find.textContaining('von ANNA vorgeschlagen'), findsOneWidget);

      await tester.tap(find.byKey(Key('linkEvent-$earlier')));
      await tester.pumpAndSettle();
      expect((await usageData(game))!['assignedEventCount'], 2);

      await tester.tap(find.byKey(Key('linkEvent-$earlier')));
      await tester.pumpAndSettle();
      expect((await usageData(game))!['assignedEventCount'], 1);
    });

    testWidgets('Dialog ohne geplante Termine zeigt Leerzustand', (
      tester,
    ) async {
      final game = await addGame('anna', 'Catan');
      await openAs(tester, 'ben');
      await tester.tap(find.text('Spiele').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('proposeSuggestion-$game')));
      await tester.pumpAndSettle();
      expect(find.text('Keine geplanten Termine'), findsOneWidget);
    });

    testWidgets('zugeordnetes eigenes Spiel: Löschen im Menü gesperrt', (
      tester,
    ) async {
      final event = await addEvent(DateTime(2026, 12, 4, 19));
      final game = await addGame('ben', 'Azul');
      await links.link(eventId: event, suggestionId: game, userId: 'ben');
      await openAs(tester, 'ben');
      await tester.tap(find.text('Spiele').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('suggestionMenu-$game')));
      await tester.pumpAndSettle();
      final item = tester.widget<PopupMenuItem<String>>(
        find.byKey(Key('deleteSuggestion-$game')),
      );
      expect(item.enabled, isFalse);
    });

    testWidgets('Bearbeiten sperrt nur Titel und Beschreibung bei Zuordnung', (
      tester,
    ) async {
      final event = await addEvent(DateTime(2026, 12, 4, 19));
      final game = await addGame('ben', 'Azul');
      await links.link(eventId: event, suggestionId: game, userId: 'ben');
      await openAs(tester, 'ben');
      await tester.tap(find.text('Spiele').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('suggestionMenu-$game')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('editSuggestion-$game')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('suggestionLockedHint')), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const Key('suggestionTitleField')),
            )
            .enabled,
        isFalse,
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const Key('suggestionDescriptionField')),
            )
            .enabled,
        isFalse,
      );
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('suggestionMinField')))
            .enabled,
        isTrue,
      );
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('suggestionMaxField')))
            .enabled,
        isTrue,
      );
    });

    testWidgets('Termin-Screen zeigt zugeordnete Spiele ohne Voting', (
      tester,
    ) async {
      final event = await addEvent(DateTime(2026, 12, 4, 19));
      final game = await addGame('anna', 'Catan');
      await addGame('anna', 'Nicht zugeordnet');
      await links.link(eventId: event, suggestionId: game, userId: 'ben');

      await openAs(tester, 'ben');
      await tester.scrollUntilVisible(find.text('Vorgeschlagene Spiele'), 200);
      expect(find.byKey(Key('eventGame-$game')), findsOneWidget);
      expect(find.text('Catan'), findsOneWidget);
      expect(find.text('Nicht zugeordnet'), findsNothing);
      expect(find.byIcon(Icons.thumb_up_outlined), findsNothing);
    });

    testWidgets('Termin-Screen ohne Zuordnung zeigt Leerhinweis', (
      tester,
    ) async {
      await addEvent(DateTime(2026, 12, 4, 19));
      await openAs(tester, 'ben');
      await tester.scrollUntilVisible(
        find.byKey(const Key('eventGamesEmpty')),
        200,
      );
      expect(find.byKey(const Key('eventGamesEmpty')), findsOneWidget);
    });
  });
}
