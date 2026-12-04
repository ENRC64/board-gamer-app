import 'package:board_gamer_app/core/models/game_vote_model.dart';
import 'package:board_gamer_app/features/games/domain/game_vote_results.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

GameVoteModel _vote(String user, String game, bool approve) => GameVoteModel(
  eventId: 'e',
  suggestionId: game,
  userId: user,
  approve: approve,
  createdAt: null,
);

void main() {
  group('rankGameVotes', () {
    test(
      'zählt nur Zustimmungen, sortiert absteigend, Gleichstand nach Titel',
      () {
        final ranked = rankGameVotes(
          titlesById: {
            'a': 'Catan',
            'b': 'Azul',
            'c': 'Carcassonne',
            'd': 'Zug',
          },
          votes: [
            _vote('u1', 'a', true),
            _vote('u2', 'a', true),
            _vote('u1', 'b', true),
            _vote('u1', 'c', true),
            _vote('u2', 'c', false),
            _vote('u2', 'x', true),
          ],
        );
        expect(
          [for (final r in ranked) r.title],
          ['Catan', 'Azul', 'Carcassonne', 'Zug'],
        );
        expect([for (final r in ranked) r.votes], [2, 1, 1, 0]);
      },
    );
  });

  group('Voting in der Spieleliste', () {
    late FakeFirebaseFirestore db;

    Future<String> setUpEvent({
      String status = 'planned',
      DateTime? deadline,
    }) async {
      final event = await db.collection('events').add({
        'date': Timestamp.fromDate(DateTime(2026, 12, 4, 19)),
        'hostId': 'anna',
        'hostName': 'ANNA',
        'address': 'Hauptstr. 1, 10115 Berlin',
        'status': status,
        if (deadline != null) 'votingDeadline': Timestamp.fromDate(deadline),
      });
      for (final g in [('g1', 'Catan'), ('g2', 'Azul')]) {
        await db.collection('gameSuggestions').doc(g.$1).set({
          'title': g.$2,
          'description': '',
          'minPlayers': 2,
          'maxPlayers': 4,
          'userId': 'anna',
          'createdAt': Timestamp.fromDate(DateTime(2026, 11, 1)),
        });
        await event.collection('assignedGameSuggestions').doc(g.$1).set({
          'suggestionId': g.$1,
          'assignedByUserId': 'anna',
          'createdAt': Timestamp.fromDate(DateTime(2026, 11, 2)),
        });
      }
      return event.id;
    }

    Future<void> open(WidgetTester tester, String uid) async {
      await pumpApp(
        tester,
        auth: MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(uid: uid, email: '$uid@x.de', displayName: uid),
        ),
        firestore: db,
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('votingResultsButton')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    }

    setUp(() async {
      db = FakeFirebaseFirestore();
      for (final u in ['anna', 'ben']) {
        await db.collection('users').doc(u).set({
          'displayName': u.toUpperCase(),
          'email': '$u@x.de',
          'address': 'Weg 1',
          'createdAt': Timestamp.fromDate(DateTime(2026, 11, 1)),
        });
      }
    });

    Future<void> tapKey(WidgetTester tester, String key) async {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    testWidgets('Auswahl, Abgeben, Chips gesperrt, Reset, erneut wählen', (
      tester,
    ) async {
      final id = await setUpEvent();
      await open(tester, 'ben');

      await tapKey(tester, 'voteChip-g1');
      // Noch nichts gespeichert.
      expect(
        (await db.collection('events').doc(id).collection('gameVotes').get())
            .docs,
        isEmpty,
      );

      await tapKey(tester, 'submitVotingButton');
      final votes = await db
          .collection('events')
          .doc(id)
          .collection('gameVotes')
          .get();
      expect(
        {for (final d in votes.docs) d.id: d.data()['approve']},
        {'ben_g1': true, 'ben_g2': false},
      );
      expect(find.byKey(const Key('submitVotingButton')), findsNothing);
      expect(find.byKey(const Key('resetVotingButton')), findsOneWidget);
      expect(
        tester
            .widget<FilterChip>(find.byKey(const Key('voteChip-g1')))
            .selected,
        isTrue,
      );
      expect(
        tester
            .widget<FilterChip>(find.byKey(const Key('voteChip-g1')))
            .onSelected,
        isNull,
      );

      await tapKey(tester, 'resetVotingButton');
      expect(
        (await db.collection('events').doc(id).collection('gameVotes').get())
            .docs,
        isEmpty,
      );
      expect(find.byKey(const Key('submitVotingButton')), findsOneWidget);
      expect(
        tester
            .widget<FilterChip>(find.byKey(const Key('voteChip-g2')))
            .onSelected,
        isNotNull,
      );
    });

    testWidgets('Zwischenstand zeigt Stimmen sortiert, ohne Namen', (
      tester,
    ) async {
      final id = await setUpEvent();
      final votes = db.collection('events').doc(id).collection('gameVotes');
      await votes.doc('anna_g2').set({
        'suggestionId': 'g2',
        'userId': 'anna',
        'approve': true,
      });
      await votes.doc('anna_g1').set({
        'suggestionId': 'g1',
        'userId': 'anna',
        'approve': false,
      });
      await open(tester, 'ben');

      await tapKey(tester, 'votingResultsButton');
      expect(find.text('Zwischenstand'), findsWidgets);
      expect(
        tester.widget<Text>(find.byKey(const Key('gameVoteResultsTitle'))).data,
        'Zwischenstand',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('gameVoteResultsTitle')))
            .textAlign,
        TextAlign.center,
      );
      expect(find.byKey(const Key('gameVoteRank-g2')), findsOneWidget);
      expect(find.byKey(const Key('gameVoteRank-g1')), findsOneWidget);
      final titleStyle = tester
          .widget<Text>(find.byKey(const Key('gameVoteResultTitle-g2')))
          .style;
      final voteStyle = tester
          .widget<Text>(find.byKey(const Key('gameVoteCount-g2')))
          .style;
      expect(voteStyle?.fontSize, titleStyle?.fontSize);
      final azul = tester.getTopLeft(
        find.byKey(const Key('gameVoteResult-g2')),
      );
      final catan = tester.getTopLeft(
        find.byKey(const Key('gameVoteResult-g1')),
      );
      expect(azul.dy, lessThan(catan.dy));
      expect(
        tester.getTopLeft(find.byKey(const Key('gameVoteRank-g2'))).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const Key('gameVoteRank-g1'))).dy,
        ),
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('ANNA', skipOffstage: false),
        ),
        findsNothing,
      );
    });

    testWidgets('Nice-Chip steht rechts in der Spielzeile', (tester) async {
      await setUpEvent();
      await open(tester, 'ben');
      final chip = find.byKey(const Key('voteChip-g1'));
      expect(find.descendant(of: chip, matching: find.text('Nice')), findsOne);
      expect(
        find.descendant(
          of: find.byKey(const Key('eventGame-g1')),
          matching: find.byIcon(Icons.extension_outlined),
        ),
        findsOneWidget,
      );
      final title = tester.getTopLeft(find.text('Catan'));
      expect(tester.getTopLeft(chip).dx, greaterThan(title.dx + 100));
      expect(tester.getCenter(chip).dy, greaterThan(title.dy));
      expect(tester.getTopLeft(chip).dy, lessThan(title.dy + 40));
    });

    testWidgets('Geschlossenes Voting: gesperrt, Button „Ergebnis“', (
      tester,
    ) async {
      await setUpEvent(deadline: DateTime(2026, 11, 20, 11));
      await open(tester, 'ben');

      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('submitVotingButton')))
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<FilterChip>(find.byKey(const Key('voteChip-g1')))
            .onSelected,
        isNull,
      );
      await tapKey(tester, 'votingResultsButton');
      expect(
        tester.widget<Text>(find.byKey(const Key('gameVoteResultsTitle'))).data,
        'Ergebnis',
      );
    });

    testWidgets('Nicht geplanter Termin: Abgeben nicht möglich', (
      tester,
    ) async {
      await setUpEvent(status: 'active');
      await open(tester, 'ben');
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('submitVotingButton')))
            .onPressed,
        isNull,
      );
    });

    testWidgets('Reset nach Fristende deaktiviert', (tester) async {
      final id = await setUpEvent(deadline: DateTime(2026, 11, 20, 11));
      await db
          .collection('events')
          .doc(id)
          .collection('gameVotes')
          .doc('ben_g1')
          .set({'suggestionId': 'g1', 'userId': 'ben', 'approve': true});
      await open(tester, 'ben');
      expect(
        tester
            .widget<OutlinedButton>(find.byKey(const Key('resetVotingButton')))
            .onPressed,
        isNull,
      );
    });
  });
}
