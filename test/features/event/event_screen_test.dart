import 'package:board_gamer_app/core/models/event_model.dart';
import 'package:board_gamer_app/features/event/presentation/event_card.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  late FakeFirebaseFirestore db;

  Future<void> addUser(String uid, int day, {String address = 'Weg 1'}) =>
      db.collection('users').doc(uid).set({
        'displayName': uid.toUpperCase(),
        'email': '$uid@x.de',
        'address': address,
        'createdAt': Timestamp.fromDate(DateTime(2026, 11, day)),
      });

  Future<String> addEvent({String status = 'planned'}) async {
    final doc = await db.collection('events').add({
      'date': Timestamp.fromDate(DateTime(2026, 12, 4, 19)),
      'hostId': 'anna',
      'hostName': 'ANNA',
      'address': 'Hauptstr. 1, 10115 Berlin',
      'status': status,
    });
    return doc.id;
  }

  /// Scrollt [finder] vollständig ins Bild (nicht nur angeschnitten).
  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder, 200);
    await tester.drag(find.byType(ListView), const Offset(0, -150));
    await tester.pumpAndSettle();
  }

  Future<void> openAs(WidgetTester tester, String uid) => pumpApp(
    tester,
    auth: MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(uid: uid, email: '$uid@x.de', displayName: uid),
    ),
    firestore: db,
  );

  setUp(() async {
    db = FakeFirebaseFirestore();
    await addUser('anna', 1, address: 'Hauptstr. 1, 10115 Berlin');
    await addUser('ben', 2);
  });

  group('Kein Termin (Empty State)', () {
    testWidgets('Nächster Gastgeber sieht „Termin ansetzen“', (tester) async {
      await openAs(tester, 'anna');
      expect(find.text('Du bist als Nächstes Gastgeber:in'), findsOneWidget);
      expect(find.text('Termin ansetzen'), findsOneWidget);
    });

    testWidgets('Andere sehen, wer als Nächstes einlädt', (tester) async {
      await openAs(tester, 'ben');
      expect(find.text('Noch kein Termin'), findsOneWidget);
      expect(
        find.text('Als Nächstes lädt ANNA ein und legt den Termin fest.'),
        findsOneWidget,
      );
      expect(find.text('Termin ansetzen'), findsNothing);
    });

    testWidgets('Gastgeber ohne Adresse wird zum Profil geschickt', (
      tester,
    ) async {
      await db.collection('users').doc('anna').update({'address': ''});
      await openAs(tester, 'anna');
      await tester.tap(find.text('Zum Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Profil'), findsWidgets);
      expect(find.byKey(const Key('profileAddressField')), findsOneWidget);
    });
  });

  group('Termin vorhanden', () {
    testWidgets('Karte zeigt Datum, Uhrzeit, Countdown, Gastgeber, Adresse', (
      tester,
    ) async {
      await addEvent();
      await openAs(tester, 'ben');

      expect(find.text('Freitag, 4. Dezember 2026'), findsOneWidget);
      expect(find.text('19:00 Uhr'), findsOneWidget);
      expect(find.text('in 14 Tagen und 7 Stunden'), findsOneWidget);
      expect(find.text('ANNA'), findsOneWidget);
      expect(find.text('Hauptstr. 1, 10115 Berlin'), findsOneWidget);
      expect(find.text('In Karten öffnen'), findsOneWidget);
      expect(find.text('Geplant'), findsOneWidget);
      // ben ist nicht Gastgeber → keine Host-Aktionen
      expect(find.byKey(const Key('startButton')), findsNothing);
      expect(find.byKey(const Key('votingHostPanel')), findsNothing);
      expect(find.byKey(const Key('eventGamesVotingStatus')), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('eventGamesVotingStatus')))
            .data,
        'Voting (offen)',
      );
    });

    testWidgets('Gastgeber sieht Voting-Frist und kann sie sofort schließen', (
      tester,
    ) async {
      final id = await addEvent();
      await openAs(tester, 'anna');

      await scrollTo(tester, find.byKey(const Key('votingHostPanel')));
      expect(
        tester.widget<Text>(find.byKey(const Key('votingTitle'))).data,
        'Voting (offen)',
      );
      await tester.tap(find.byKey(const Key('votingTitle')));
      await tester.pumpAndSettle();
      final emptyHint = find.descendant(
        of: find.byKey(const Key('votingHostPanel')),
        matching: find.byKey(const Key('votingGamesEmpty')),
      );
      expect(emptyHint, findsOneWidget);
      await db
          .collection('events')
          .doc(id)
          .collection('assignedGameSuggestions')
          .doc('suggestion-1')
          .set({
            'suggestionId': 'suggestion-1',
            'assignedByUserId': 'anna',
            'createdAt': Timestamp.fromDate(testNow),
          });
      await tester.pumpAndSettle();
      expect(emptyHint, findsNothing);
      expect(find.byKey(const Key('setVotingDeadlineButton')), findsOneWidget);
      expect(find.byKey(const Key('closeVotingButton')), findsOneWidget);

      await tester.tap(find.byKey(const Key('closeVotingButton')));
      await tester.pumpAndSettle();

      final updated = await db.collection('events').doc(id).get();
      expect(updated.data()!['votingDeadline'], Timestamp.fromDate(testNow));
      expect(
        tester.widget<Text>(find.byKey(const Key('votingTitle'))).data,
        'Voting (geschlossen - 20.11.2026 12:00)',
      );
      expect(find.byKey(const Key('closeVotingButton')), findsNothing);
      expect(
        find.byKey(const Key('clearVotingDeadlineButton')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('clearVotingDeadlineButton')));
      await tester.pumpAndSettle();
      expect(
        (await db.collection('events').doc(id).get())['votingDeadline'],
        isNull,
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('votingTitle'))).data,
        'Voting (offen)',
      );
    });

    testWidgets('Offenes Voting zeigt die zukünftige Frist im Titel', (
      tester,
    ) async {
      final id = await addEvent();
      await db.collection('events').doc(id).update({
        'votingDeadline': Timestamp.fromDate(DateTime(2026, 12, 14, 19, 45)),
      });
      await openAs(tester, 'anna');

      await scrollTo(tester, find.byKey(const Key('votingHostPanel')));
      expect(
        tester.widget<Text>(find.byKey(const Key('votingTitle'))).data,
        'Voting (offen - 14.12.2026 19:45)',
      );
    });

    testWidgets(
      'Voting-Frist kann nur bei geplantem Termin aufgehoben werden',
      (tester) async {
        final id = await addEvent(status: 'active');
        await db.collection('events').doc(id).update({
          'votingDeadline': Timestamp.fromDate(DateTime(2026, 12, 1, 18)),
        });
        await openAs(tester, 'anna');

        await scrollTo(tester, find.byKey(const Key('votingHostPanel')));
        await tester.tap(find.byKey(const Key('votingTitle')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('clearVotingDeadlineButton')),
          findsNothing,
        );
        expect(find.byKey(const Key('closeVotingButton')), findsNothing);
        expect(
          tester.widget<Text>(find.byKey(const Key('votingTitle'))).data,
          'Voting (geschlossen - 01.12.2026 18:00)',
        );
      },
    );

    testWidgets(
      'Voting ohne Frist ist bei nicht geplantem Termin geschlossen',
      (tester) async {
        await addEvent(status: 'active');
        await openAs(tester, 'anna');

        await scrollTo(tester, find.byKey(const Key('votingHostPanel')));
        expect(
          tester.widget<Text>(find.byKey(const Key('votingTitle'))).data,
          'Voting (geschlossen)',
        );
      },
    );

    testWidgets('Gastgeber startet und beendet den Abend', (tester) async {
      final id = await addEvent();
      await openAs(tester, 'anna');
      expect(find.text('ANNA (du)'), findsOneWidget);

      await tester.tap(find.byKey(const Key('startButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Starten'));
      await tester.pumpAndSettle();

      expect(find.text('Läuft gerade'), findsOneWidget);
      expect((await db.collection('events').doc(id).get())['status'], 'active');

      await tester.tap(find.byKey(const Key('finishButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Beenden'));
      await tester.pumpAndSettle();

      expect(
        (await db.collection('events').doc(id).get())['status'],
        'completed',
      );
      // Abgeschlossen → kein kommender Termin mehr; ben ist nun dran
      expect(find.text('Noch kein Termin'), findsOneWidget);
    });

    testWidgets('Gastgeber sagt Termin ab und Historie bleibt erhalten', (
      tester,
    ) async {
      final id = await addEvent();
      await openAs(tester, 'anna');

      await scrollTo(tester, find.byKey(const Key('cancelButton')));
      await tester.tap(find.byKey(const Key('cancelButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Absagen'));
      await tester.pumpAndSettle();

      final cancelled = await db.collection('events').doc(id).get();
      expect(cancelled.exists, isTrue);
      expect(cancelled.data()!['status'], 'cancelled');
      expect(find.text('Termin ansetzen'), findsOneWidget);
    });
  });

  group('Quick-Status', () {
    testWidgets('Leerer Verlauf zeigt Hinweis', (tester) async {
      await addEvent();
      await openAs(tester, 'ben');
      await scrollTo(tester, find.text('Noch keine Statusmeldungen'));
      expect(find.text('Noch keine Statusmeldungen'), findsOneWidget);
    });

    testWidgets('Chip sendet Meldung, sie erscheint im Verlauf', (
      tester,
    ) async {
      final id = await addEvent();
      await openAs(tester, 'ben');

      await scrollTo(tester, find.text('+15 Min'));
      await tester.tap(find.text('+15 Min'));
      await tester.pumpAndSettle();

      final msgs = await db
          .collection('events')
          .doc(id)
          .collection('statusMessages')
          .get();
      expect(msgs.docs.single['text'], '+15 Min');
      expect(msgs.docs.single['userId'], 'ben');
      expect(msgs.docs.single['userName'], 'BEN');
      await scrollTo(tester, find.textContaining('Du ·'));
      expect(find.textContaining('Du ·'), findsOneWidget);
    });

    testWidgets('Freitext über Dialog', (tester) async {
      final id = await addEvent();
      await openAs(tester, 'ben');

      await scrollTo(tester, find.byKey(const Key('freeTextChip')));
      await tester.tap(find.byKey(const Key('freeTextChip')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('freeTextField')),
        'Bringe Chips mit',
      );
      await tester.tap(find.text('Senden'));
      await tester.pumpAndSettle();

      final msgs = await db
          .collection('events')
          .doc(id)
          .collection('statusMessages')
          .get();
      expect(msgs.docs.single['text'], 'Bringe Chips mit');
    });
  });

  group('Bewertung-Button', () {
    Future<String> addCompleted() async {
      final doc = await db.collection('events').add({
        'date': Timestamp.fromDate(DateTime(2026, 11, 20, 19)),
        'hostId': 'ben',
        'hostName': 'BEN',
        'address': 'Weg 1',
        'status': 'completed',
      });
      return doc.id;
    }

    Future<void> openHistory(WidgetTester tester, String uid) async {
      await openAs(tester, uid);
      await tester.tap(find.byKey(const Key('historyButton')));
      await tester.pumpAndSettle();
    }

    Future<void> tapKey(WidgetTester tester, String key) async {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    Future<void> openDialogAndRateAll(WidgetTester tester) async {
      await openHistory(tester, 'anna');
      await tapKey(tester, 'ratingButton');
      await tapKey(tester, 'star-host-4');
      await tapKey(tester, 'star-food-5');
      await tapKey(tester, 'star-evening-3');
    }

    bool okEnabled(WidgetTester tester) =>
        tester
            .widget<FilledButton>(find.byKey(const Key('ratingOkButton')))
            .onPressed !=
        null;

    testWidgets('Dialog: Ok erst aktiv, wenn alle Kategorien Sterne haben', (
      tester,
    ) async {
      await addCompleted();
      await openHistory(tester, 'anna');
      await tapKey(tester, 'ratingButton');

      expect(find.text('Gastgeber:in'), findsWidgets);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Essen'),
        ),
        findsOneWidget,
      );
      expect(find.text('Abend allgemein'), findsOneWidget);
      expect(okEnabled(tester), isFalse);
      // Abbrechen und Ok stehen in einer Reihe, Ok rechts
      final cancel = find.byKey(const Key('ratingCancelButton'));
      final ok = find.byKey(const Key('ratingOkButton'));
      expect(
        (tester.getCenter(cancel).dy - tester.getCenter(ok).dy).abs(),
        lessThan(2),
      );
      expect(tester.getCenter(ok).dx, greaterThan(tester.getCenter(cancel).dx));
      // Titel mittig im Dialog
      expect(
        tester.getCenter(find.text('Bewertung').last).dx,
        closeTo(tester.getCenter(find.byType(AlertDialog)).dx, 1),
      );
      await tapKey(tester, 'star-host-4');
      await tapKey(tester, 'star-food-5');
      expect(okEnabled(tester), isFalse);
      await tapKey(tester, 'star-evening-3');
      expect(okEnabled(tester), isTrue);
    });

    testWidgets('Abbrechen verwirft die Eingaben', (tester) async {
      final id = await addCompleted();
      await openDialogAndRateAll(tester);
      await tapKey(tester, 'ratingCancelButton');

      expect(find.text('Bewertung'), findsOneWidget); // nur der Button
      expect(
        (await db.collection('events').doc(id).collection('ratings').get())
            .docs,
        isEmpty,
      );
      // erneut öffnen: Eingaben sind weg
      await tapKey(tester, 'ratingButton');
      expect(okEnabled(tester), isFalse);
    });

    testWidgets('Rückfrage „Nein“ bricht ab, nichts wird gespeichert', (
      tester,
    ) async {
      final id = await addCompleted();
      await openDialogAndRateAll(tester);
      await tapKey(tester, 'ratingOkButton');
      expect(
        find.text('Soll die Bewertung abgesendet werden?'),
        findsOneWidget,
      );
      final no = find.byKey(const Key('ratingConfirmNo'));
      final yes = find.byKey(const Key('ratingConfirmYes'));
      expect(
        (tester.getCenter(no).dy - tester.getCenter(yes).dy).abs(),
        lessThan(2),
      );
      expect(tester.getCenter(yes).dx, greaterThan(tester.getCenter(no).dx));
      await tapKey(tester, 'ratingConfirmNo');

      expect(find.byKey(const Key('ratingOkButton')), findsOneWidget);
      expect(
        (await db.collection('events').doc(id).collection('ratings').get())
            .docs,
        isEmpty,
      );
    });

    testWidgets('Rückfrage „Ja“ speichert und deaktiviert den Button', (
      tester,
    ) async {
      final id = await addCompleted();
      await openDialogAndRateAll(tester);
      await tapKey(tester, 'ratingOkButton');
      await tapKey(tester, 'ratingConfirmYes');

      final doc = await db
          .collection('events')
          .doc(id)
          .collection('ratings')
          .doc('anna')
          .get();
      expect(doc.data()!['hostRating'], 4);
      expect(doc.data()!['foodRating'], 5);
      expect(doc.data()!['eveningRating'], 3);
      expect(find.byKey(const Key('ratingOkButton')), findsNothing);
      expect(find.text('Bewertet'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(find.text('Gesamtbewertung: ★ 4,0 (1)'), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(find.byKey(const Key('ratingButton')))
            .onPressed,
        isNull,
      );
    });

    testWidgets('Gesamtbewertung: ohne Bewertungen „–“', (tester) async {
      await addCompleted();
      await openHistory(tester, 'anna');
      expect(find.text('Gesamtbewertung: –'), findsOneWidget);
    });

    testWidgets('Gesamtbewertung unter dem Status, Tap zeigt Durchschnitte', (
      tester,
    ) async {
      final id = await addCompleted();
      await db.doc('events/$id/ratingSummary/summary').set({
        'count': 5,
        'hostSum': 22,
        'foodSum': 21,
        'eveningSum': 22,
      });
      await openHistory(tester, 'ben');

      final row = find.byKey(const Key('ratingSummaryRow'));
      expect(find.text('Gesamtbewertung: ★ 4,3 (5)'), findsOneWidget);
      // tippbarer Wert fett und in der Primärfarbe
      final value =
          (tester
                          .widget<Text>(find.text('Gesamtbewertung: ★ 4,3 (5)'))
                          .textSpan!
                      as TextSpan)
                  .children!
                  .single
              as TextSpan;
      expect(value.text, '★ 4,3 (5)');
      expect(value.style!.fontWeight, FontWeight.bold);
      expect(
        value.style!.color,
        Theme.of(tester.element(row)).colorScheme.primary,
      );
      expect(
        tester.getTopLeft(row).dy,
        greaterThan(tester.getBottomLeft(find.text('Abgeschlossen')).dy),
      );

      await tester.tap(row);
      await tester.pumpAndSettle();
      String average(String key) =>
          tester.widget<Text>(find.byKey(Key('average-$key'))).data!;
      expect(average('host'), '4,4');
      expect(average('food'), '4,2');
      expect(average('evening'), '4,4');

      await tapKey(tester, 'ratingSummaryCloseButton');
      expect(find.byKey(const Key('average-host')), findsNothing);
    });

    testWidgets('Bereits bewertet: „Bewertet“ mit Haken, deaktiviert', (
      tester,
    ) async {
      final id = await addCompleted();
      await db
          .collection('events')
          .doc(id)
          .collection('ratings')
          .doc('anna')
          .set({'hostRating': 1, 'foodRating': 1, 'eveningRating': 1});
      await openHistory(tester, 'anna');
      final button = tester.widget<OutlinedButton>(
        find.byKey(const Key('ratingButton')),
      );
      expect(button.onPressed, isNull);
      expect(find.text('Bewertet'), findsOneWidget);
      expect(find.text('Bewertung'), findsNothing);
      expect(find.byIcon(Icons.check), findsOneWidget);
    });

    testWidgets('Spieler:in: aktiv, in der Zeile des Status-Tags', (
      tester,
    ) async {
      await addCompleted();
      await openHistory(tester, 'anna');
      final button = tester.widget<OutlinedButton>(
        find.byKey(const Key('ratingButton')),
      );
      expect(button.onPressed, isNotNull);
      expect(find.text('Bewertung'), findsOneWidget);
      final chipY = tester.getCenter(find.text('Abgeschlossen')).dy;
      final buttonY = tester.getCenter(find.text('Bewertung')).dy;
      expect((chipY - buttonY).abs(), lessThan(4));
      expect(
        tester.getTopRight(find.byKey(const Key('ratingButton'))).dx,
        greaterThan(tester.getTopRight(find.text('Abgeschlossen')).dx),
      );
    });

    testWidgets('Gastgeber:in: deaktiviert', (tester) async {
      await addCompleted();
      await openHistory(tester, 'ben');
      final button = tester.widget<OutlinedButton>(
        find.byKey(const Key('ratingButton')),
      );
      expect(button.onPressed, isNull);
      expect(find.text('Bewertung'), findsOneWidget);
      expect(find.byIcon(Icons.star_outline), findsOneWidget);
      expect(find.text('Bewertet'), findsNothing);
    });

    for (final status in EventStatus.values.where(
      (s) => s != EventStatus.completed,
    )) {
      testWidgets('Status ${status.name}: kein Button', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: EventCard(
                event: EventModel(
                  id: 'e1',
                  date: DateTime(2026, 12, 4, 19),
                  hostId: 'anna',
                  hostName: 'ANNA',
                  address: 'Weg 1',
                  status: status,
                ),
                now: DateTime(2026, 12, 1),
                isHost: false,
              ),
            ),
          ),
        );
        expect(find.byKey(const Key('ratingButton')), findsNothing);
        expect(find.byKey(const Key('ratingSummaryRow')), findsNothing);
      });
    }
  });

  group('Verlauf', () {
    testWidgets('Button öffnet Verlauf mit abgeschlossenen Terminen', (
      tester,
    ) async {
      await db.collection('events').add({
        'date': Timestamp.fromDate(DateTime(2026, 11, 20, 19)),
        'hostId': 'ben',
        'hostName': 'BEN',
        'address': 'Weg 1',
        'status': 'completed',
      });
      await openAs(tester, 'anna');

      expect(find.byIcon(Icons.calendar_month), findsOneWidget);
      await tester.tap(find.byKey(const Key('historyButton')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('historyList')), findsOneWidget);
      expect(find.text('Freitag, 20. November 2026'), findsOneWidget);
      expect(find.text('Abgeschlossen'), findsOneWidget);
    });

    testWidgets('Leerer Verlauf zeigt Hinweis', (tester) async {
      await openAs(tester, 'anna');
      await tester.tap(find.byKey(const Key('historyButton')));
      await tester.pumpAndSettle();
      expect(find.text('Noch keine abgeschlossenen Abende'), findsOneWidget);
    });
  });
}
