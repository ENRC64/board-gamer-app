import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/rating_summary_model.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../auth/data/auth_repository.dart';
import 'rating_repository.dart';

final ratingRepositoryProvider = Provider<RatingRepository>(
  (ref) => RatingRepository(ref.watch(firestoreProvider)),
);

/// hat der angemeldete Nutzer diesen Termin bereits bewertet? Live.
/// - `family` = eine Instanz je Termin-ID
/// - ohne angemeldeten Nutzer gilt der Termin als nicht bewertet
final hasRatedProvider = StreamProvider.family<bool, String>((ref, eventId) {
  final uid = ref.watch(authStateProvider).value?.uid;
  if (uid == null) return Stream.value(false);
  return ref.watch(ratingRepositoryProvider).watchHasRated(eventId, uid);
});

/// anonyme Zusammenfassung (Anzahl, Durchschnitte) der Bewertungen eines
/// Termins. Live; `family` = eine Instanz je Termin-ID.
final ratingSummaryProvider = StreamProvider.family<RatingSummaryModel, String>(
  (ref, eventId) =>
      ref.watch(ratingRepositoryProvider).watchRatingSummary(eventId),
);
