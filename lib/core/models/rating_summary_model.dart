/// Zusammenfassung aller Bewertungen eines Spieleabends (anonym).
/// - gespeichert unter `/events/{eventId}/ratingSummary/summary`
/// - enthält nur Anzahl und Summen je Kategorie, keine Einzelbewertungen
///   -> alle Mitglieder dürfen sie lesen
/// - wird beim Bewerten im selben Batch wie die Bewertung fortgeschrieben
class RatingSummaryModel {
  const RatingSummaryModel({
    required this.count,
    required this.hostSum,
    required this.foodSum,
    required this.eveningSum,
  });

  /// noch keine Bewertungen
  static const empty = RatingSummaryModel(
    count: 0,
    hostSum: 0,
    foodSum: 0,
    eveningSum: 0,
  );

  /// feste Dokument-ID des Aggregats
  static const docId = 'summary';

  final int count;
  final int hostSum;
  final int foodSum;
  final int eveningSum;

  double? _average(int sum) => count > 0 ? sum / count : null;

  /// Durchschnitt je Kategorie; `null`, solange niemand bewertet hat.
  double? get hostAverage => _average(hostSum);
  double? get foodAverage => _average(foodSum);
  double? get eveningAverage => _average(eveningSum);

  /// Gesamtdurchschnitt = Mittel der drei Kategorie-Durchschnitte.
  double? get overallAverage =>
      count > 0 ? (hostSum + foodSum + eveningSum) / (3 * count) : null;

  /// Anzeige mit einer Nachkommastelle und Komma, z. B. „4,3“;
  /// ohne Wert „–“.
  static String format(double? value) =>
      value == null ? '–' : value.toStringAsFixed(1).replaceAll('.', ',');

  factory RatingSummaryModel.fromMap(Map<String, dynamic> map) {
    int intOf(String key) => (map[key] as num?)?.toInt() ?? 0;

    return RatingSummaryModel(
      count: intOf('count'),
      hostSum: intOf('hostSum'),
      foodSum: intOf('foodSum'),
      eveningSum: intOf('eveningSum'),
    );
  }

  Map<String, dynamic> toMap() => {
    'count': count,
    'hostSum': hostSum,
    'foodSum': foodSum,
    'eveningSum': eveningSum,
  };

  @override
  bool operator ==(Object other) =>
      other is RatingSummaryModel &&
      other.count == count &&
      other.hostSum == hostSum &&
      other.foodSum == foodSum &&
      other.eveningSum == eveningSum;

  @override
  int get hashCode => Object.hash(count, hostSum, foodSum, eveningSum);
}
