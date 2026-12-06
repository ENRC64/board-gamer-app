import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

/// prüft, dass die laufende app nach der frist das ergebnis einträgt.
/// - testNow (fest in den tests) ist der 20.11.2026, 12:00
void main() {
  late FakeFirebaseFirestore db;
  late DocumentReference<Map<String, dynamic>> event;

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
    event = await db.collection('events').add({
      'date': Timestamp.fromDate(DateTime(2026, 11, 21, 19)),
      'hostId': 'anna',
      'hostName': 'Anna',
      'address': 'Weg 1',
      'status': 'planned',
      'foodVotingDeadline': Timestamp.fromDate(foodDeadline),
    });
  }

  Future<void> addVotes(Map<String, String> categoryByUser) async {
    for (final entry in categoryByUser.entries) {
      await event.collection('foodVotes').doc(entry.key).set({
        'userId': entry.key,
        'category': entry.value,
      });
    }
  }

  Future<String?> openAppAndReadResult(WidgetTester tester) async {
    await pumpApp(
      tester,
      auth: MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'ben', email: 'ben@x.de'),
      ),
      firestore: db,
    );
    final saved = await event.get();
    return saved.data()?['selectedFoodCategory'] as String?;
  }

  testWidgets('Frist vorbei, klare Mehrheit -> Ergebnis eingetragen', (
    tester,
  ) async {
    await saveEvent(DateTime(2026, 11, 19, 19));
    await addVotes({'anna': 'Burger', 'ben': 'Burger', 'cem': 'Indisch'});
    expect(await openAppAndReadResult(tester), 'Burger');
  });

  testWidgets('Frist vorbei, Gleichstand -> kein Ergebnis', (tester) async {
    await saveEvent(DateTime(2026, 11, 19, 19));
    await addVotes({'anna': 'Burger', 'ben': 'Indisch'});
    expect(await openAppAndReadResult(tester), isNull);
  });

  testWidgets('Frist noch nicht vorbei -> kein Ergebnis', (tester) async {
    await saveEvent(DateTime(2026, 11, 20, 18));
    await addVotes({'anna': 'Burger'});
    expect(await openAppAndReadResult(tester), isNull);
  });
}
