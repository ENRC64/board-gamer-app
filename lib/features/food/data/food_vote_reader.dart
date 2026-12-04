import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/firebase_providers.dart';
import '../../auth/data/auth_repository.dart';

/// (Enrico) hat der angemeldete nutzer beim termin schon fürs essen
/// abgestimmt?
/// - gebraucht für die erinnerung an die essensabstimmung: wer schon
///   abgestimmt hat, soll nicht erinnert werden
/// - die abstimmung selbst baut roland; diese datei liest nur, ob eine
///   stimme da ist
///
/// technisch:
/// - abgemachte stelle in firestore: `events/{eventId}/foodVotes/{uid}`
///   - ein dokument pro stimme, dokument-id = uid des mitglieds
///   -> jedes mitglied hat höchstens eine stimme, und man muss nur
///      prüfen, ob das dokument existiert
/// - live (stream): sobald jemand abstimmt, kommt sofort `true`, und die
///   erinnerung wird gelöscht
/// - `family` = eine eigene provider-instanz je termin-id
final hasVotedForFoodProvider = StreamProvider.family<bool, String>(
  _watchHasVoted,
);

// eigene funktion statt inline, damit der formatierer den kopf nicht
// unleserlich umbricht
Stream<bool> _watchHasVoted(Ref ref, String eventId) {
  final myUid = ref.watch(authStateProvider).value?.uid;
  // nicht angemeldet -> zählt als „nicht abgestimmt“
  if (myUid == null) return Stream.value(false);

  final myVote = ref
      .watch(firestoreProvider)
      .collection('events')
      .doc(eventId)
      .collection('foodVotes')
      .doc(myUid);
  return myVote.snapshots().map((snapshot) => snapshot.exists);
}
