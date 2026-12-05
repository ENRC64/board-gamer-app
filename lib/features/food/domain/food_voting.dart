import '../../../core/models/event_model.dart';
import '../../../core/models/food_vote_model.dart';

/// (Enrico) regeln der essensabstimmung: wann darf man noch wählen, wie
/// viele stimmen hat jede richtung, und welche liegt vorn?
/// - jedes mitglied wählt eine lieblingsrichtung und kann sie bis zur
///   frist ändern
/// - nach der frist steht das ergebnis fest, dann wird nicht mehr gewählt
///
/// technisch:
/// - nur reine funktionen: sie bekommen „jetzt“ als parameter und rechnen
///   nur -> kein firestore, keine uhr, in tests mit festen zeiten prüfbar
/// - `abstract final class`: nur ein behälter für zusammengehörige regeln
abstract final class FoodVoting {
  /// ist die abstimmung zum zeitpunkt [now] noch offen?
  /// - nur solange der termin geplant ist
  ///   -> läuft der abend schon, ist das essen längst bestellt
  /// - und nur vor der frist
  /// - ohne frist (alte termine) bleibt sie offen, bis der abend beginnt
  static bool isOpen(EventModel event, DateTime now) {
    final isStillPlanned = event.status == EventStatus.planned;
    final deadline = event.foodVotingDeadline;
    final isBeforeDeadline = deadline == null || now.isBefore(deadline);
    return isStillPlanned && isBeforeDeadline;
  }

  /// zählt, wie viele stimmen jede richtung hat.
  /// - nur richtungen mit mindestens einer stimme
  /// - meiste stimmen zuerst
  /// - bei gleich vielen stimmen: reihenfolge wie in der festen liste
  ///   -> die anzeige springt nicht zufällig hin und her
  /// - stimmen mit unbekannter richtung (kaputte dokumente) zählen nicht
  ///
  /// beispiel: 2× burger, 1× italienisch
  ///   -> [burger: 2, italienisch: 1]
  static List<CategoryCount> countVotes(List<FoodVoteModel> votes) {
    final counts = <CategoryCount>[];
    for (final category in FoodVoteModel.categories) {
      var votesForCategory = 0;
      for (final vote in votes) {
        if (vote.category == category) votesForCategory++;
      }
      if (votesForCategory > 0) {
        counts.add(CategoryCount(category, votesForCategory));
      }
    }

    // nach stimmen absteigend sortieren
    // - `sort` in dart ist nicht garantiert stabil, darum bei gleichstand
    //   ausdrücklich nach der position in der festen liste
    int positionOf(String category) =>
        FoodVoteModel.categories.indexOf(category);
    counts.sort((a, b) {
      final byVotes = b.votes.compareTo(a.votes);
      if (byVotes != 0) return byVotes;
      return positionOf(a.category).compareTo(positionOf(b.category));
    });
    return counts;
  }

  /// welche richtung(en) haben die meisten stimmen?
  /// - genau eine -> klare mehrheit, das ist das ergebnis
  /// - mehrere -> gleichstand, der gastgeber wählt unter diesen aus
  /// - keine (leere liste) -> niemand hat gewählt
  ///
  /// beispiel: 2× burger, 2× indisch, 1× italienisch
  ///   -> [burger, indisch] (gleichstand)
  static List<String> leadingCategories(List<FoodVoteModel> votes) {
    final counts = countVotes(votes);
    if (counts.isEmpty) return [];

    // `countVotes` sortiert schon: die erste richtung hat die meisten stimmen
    final mostVotes = counts.first.votes;
    return [
      for (final count in counts)
        if (count.votes == mostVotes) count.category,
    ];
  }
}

/// eine essensrichtung und wie viele stimmen sie hat.
class CategoryCount {
  const CategoryCount(this.category, this.votes);

  final String category;
  final int votes;
}
