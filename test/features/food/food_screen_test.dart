import 'package:board_gamer_app/core/models/food_vote_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  late FakeFirebaseFirestore db;

  setUp(() async {
    db = FakeFirebaseFirestore();
    await db.collection('users').doc('ben').set({
      'displayName': 'Ben',
      'email': 'ben@x.de',
      'address': 'Weg 1',
      'createdAt': Timestamp.fromDate(DateTime(2026, 11, 1)),
    });
  });

  Future<void> saveEvent(DateTime foodDeadline) async {
    await db.collection('events').add({
      'date': Timestamp.fromDate(DateTime(2026, 12, 4, 19)),
      'hostId': 'anna',
      'hostName': 'Anna',
      'address': 'Weg 1',
      'status': 'planned',
      'foodVotingDeadline': Timestamp.fromDate(foodDeadline),
    });
  }

  /// startet die app als ben und wechselt in den bereich „essen“
  Future<void> openFoodTab(WidgetTester tester, {String uid = 'ben'}) async {
    await pumpApp(
      tester,
      auth: MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: uid, email: '$uid@x.de'),
      ),
      firestore: db,
    );
    await tester.tap(find.text('Essen').last);
    await tester.pumpAndSettle();
  }

  testWidgets('ohne Termin erscheint der Leerzustand', (tester) async {
    await openFoodTab(tester);
    expect(find.text('Noch kein Termin'), findsOneWidget);
  });

  testWidgets('vor der Frist: offen bis … mit Countdown', (tester) async {
    // testNow ist der 20.11.2026, 12:00
    await saveEvent(DateTime(2026, 12, 2, 19));
    await openFoodTab(tester);

    final text = tester.widget<Text>(find.byKey(const Key('foodDeadlineText')));
    expect(
      text.data,
      'Offen bis 02.12.2026, 19:00 Uhr (in 12 Tagen und 7 Stunden).',
    );
  });

  testWidgets('zeigt alle Richtungen, die eigene Wahl ist markiert', (
    tester,
  ) async {
    await saveEvent(DateTime(2026, 12, 2, 19));
    final eventId = (await db.collection('events').get()).docs.single.id;
    await db
        .collection('events')
        .doc(eventId)
        .collection('foodVotes')
        .doc('ben')
        .set({'userId': 'ben', 'category': 'Asiatisch'});
    await openFoodTab(tester);

    for (final category in FoodVoteModel.categories) {
      expect(find.byKey(Key('foodCategory-$category')), findsOneWidget);
    }
    ListTile tileOf(String category) =>
        tester.widget<ListTile>(find.byKey(Key('foodCategory-$category')));
    expect(tileOf('Asiatisch').selected, isTrue);
    expect(tileOf('Italienisch').selected, isFalse);
  });

  /// liest bens gespeicherte richtung direkt aus der fake-datenbank
  Future<String?> savedCategoryOfBen() async {
    final event = (await db.collection('events').get()).docs.single;
    final vote = await event.reference.collection('foodVotes').doc('ben').get();
    return vote.data()?['category'] as String?;
  }

  testWidgets('antippen speichert die Wahl, erneutes Antippen ändert sie', (
    tester,
  ) async {
    await saveEvent(DateTime(2026, 12, 2, 19));
    await openFoodTab(tester);

    await tester.tap(find.byKey(const Key('foodCategory-Italienisch')));
    await tester.pumpAndSettle();
    expect(await savedCategoryOfBen(), 'Italienisch');
    expect(find.text('Gewählt: Italienisch'), findsOneWidget);

    await tester.tap(find.byKey(const Key('foodCategory-Burger')));
    await tester.pumpAndSettle();
    expect(await savedCategoryOfBen(), 'Burger');
  });

  testWidgets('nach der Frist: Abstimmung beendet, Liste gesperrt', (
    tester,
  ) async {
    await saveEvent(DateTime(2026, 11, 19, 19));
    await openFoodTab(tester);
    expect(
      find.text('Die Abstimmung ist beendet (Frist: 19.11.2026, 19:00 Uhr).'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('foodCategory-Italienisch')));
    await tester.pumpAndSettle();
    expect(await savedCategoryOfBen(), isNull);
  });

  testWidgets('Zwischenstand zeigt Balken je Richtung', (tester) async {
    await saveEvent(DateTime(2026, 12, 2, 19));
    final event = (await db.collection('events').get()).docs.single;
    final votes = event.reference.collection('foodVotes');
    await votes.doc('anna').set({'userId': 'anna', 'category': 'Burger'});
    await votes.doc('ben').set({'userId': 'ben', 'category': 'Burger'});
    await votes.doc('cem').set({'userId': 'cem', 'category': 'Indisch'});
    await openFoodTab(tester);

    expect(find.text('Zwischenstand (3 Stimmen)'), findsOneWidget);
    expect(find.byKey(const Key('foodBar-Burger')), findsOneWidget);
    expect(find.byKey(const Key('foodBar-Indisch')), findsOneWidget);
    expect(find.byKey(const Key('foodBar-Italienisch')), findsNothing);
  });

  testWidgets('ohne Stimmen: Hinweis statt Balken', (tester) async {
    await saveEvent(DateTime(2026, 12, 2, 19));
    await openFoodTab(tester);
    expect(find.text('Noch hat niemand gewählt.'), findsOneWidget);
  });

  /// termin mit abgelaufener frist, dazu die angegebenen stimmen
  Future<void> saveClosedEventWithVotes(
    Map<String, String> categoryByUser, {
    String? result,
  }) async {
    await saveEvent(DateTime(2026, 11, 19, 19));
    final event = (await db.collection('events').get()).docs.single.reference;
    if (result != null) {
      await event.update({'selectedFoodCategory': result});
    }
    for (final entry in categoryByUser.entries) {
      await event.collection('foodVotes').doc(entry.key).set({
        'userId': entry.key,
        'category': entry.value,
      });
    }
  }

  String resultText(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('foodResultText'))).data!;

  testWidgets('vor der Frist: keine Ergebniskarte', (tester) async {
    await saveEvent(DateTime(2026, 12, 2, 19));
    await openFoodTab(tester);
    expect(find.byKey(const Key('foodResultText')), findsNothing);
  });

  testWidgets('nach der Frist: gespeichertes Ergebnis wird angezeigt', (
    tester,
  ) async {
    await saveClosedEventWithVotes({'ben': 'Indisch'}, result: 'Burger');
    await openFoodTab(tester);
    expect(resultText(tester), 'Ergebnis: Burger');
  });

  testWidgets('nach der Frist: Gleichstand -> Gastgeber entscheidet', (
    tester,
  ) async {
    await saveClosedEventWithVotes({'anna': 'Burger', 'ben': 'Indisch'});
    await openFoodTab(tester);
    expect(
      resultText(tester),
      'Gleichstand: Indisch, Burger. Der Gastgeber entscheidet.',
    );
  });

  testWidgets('nach der Frist ohne Stimmen -> Gastgeber entscheidet', (
    tester,
  ) async {
    await saveClosedEventWithVotes({});
    await openFoodTab(tester);
    expect(
      resultText(tester),
      'Niemand hat gewählt. Der Gastgeber entscheidet.',
    );
  });

  testWidgets('Gleichstand: Gastgeber wählt, Ergebnis wird gespeichert', (
    tester,
  ) async {
    await saveClosedEventWithVotes({'anna': 'Burger', 'ben': 'Indisch'});
    await openFoodTab(tester, uid: 'anna');

    // nur die gleichplatzierten stehen zur wahl
    expect(find.byKey(const Key('hostFoodChoice-Burger')), findsOneWidget);
    expect(find.byKey(const Key('hostFoodChoice-Indisch')), findsOneWidget);
    expect(find.byKey(const Key('hostFoodChoice-Asiatisch')), findsNothing);

    await tester.tap(find.byKey(const Key('hostFoodChoice-Indisch')));
    await tester.pumpAndSettle();

    final event = (await db.collection('events').get()).docs.single;
    expect(event.data()['selectedFoodCategory'], 'Indisch');
    expect(resultText(tester), 'Ergebnis: Indisch');
  });

  testWidgets('ohne Stimmen: Gastgeber kann aus allen Richtungen wählen', (
    tester,
  ) async {
    await saveClosedEventWithVotes({});
    await openFoodTab(tester, uid: 'anna');
    for (final category in FoodVoteModel.categories) {
      expect(find.byKey(Key('hostFoodChoice-$category')), findsOneWidget);
    }
  });

  testWidgets('Gastgeber sieht „Frist ändern“, der Knopf öffnet den Kalender', (
    tester,
  ) async {
    await saveEvent(DateTime(2026, 12, 2, 19));
    await openFoodTab(tester, uid: 'anna');

    await tester.tap(find.byKey(const Key('changeFoodDeadlineButton')));
    await tester.pumpAndSettle();
    expect(find.text('Datum wählen'), findsOneWidget);
  });

  testWidgets('andere Mitglieder sehen „Frist ändern“ nicht', (tester) async {
    await saveEvent(DateTime(2026, 12, 2, 19));
    await openFoodTab(tester);
    expect(find.byKey(const Key('changeFoodDeadlineButton')), findsNothing);
  });

  testWidgets('steht das Essen fest, gibt es „Frist ändern“ nicht mehr', (
    tester,
  ) async {
    await saveClosedEventWithVotes({}, result: 'Burger');
    await openFoodTab(tester, uid: 'anna');
    expect(find.byKey(const Key('changeFoodDeadlineButton')), findsNothing);
  });

  testWidgets('andere Mitglieder sehen keine Auswahl', (tester) async {
    await saveClosedEventWithVotes({'anna': 'Burger', 'ben': 'Indisch'});
    await openFoodTab(tester);
    expect(find.byKey(const Key('hostFoodChoice-Burger')), findsNothing);
  });
}
