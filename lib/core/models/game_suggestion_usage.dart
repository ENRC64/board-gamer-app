/// Technischer Sperrzustand für globale Spielvorschläge.
/// Der Zähler wird zusammen mit Zuordnungsdokumenten atomar aktualisiert.
class GameSuggestionUsage {
  const GameSuggestionUsage({
    required this.suggestionId,
    required this.assignedEventCount,
  });

  final String suggestionId;
  final int assignedEventCount;

  bool get isAssigned => assignedEventCount > 0;

  factory GameSuggestionUsage.fromMap(
    String suggestionId,
    Map<String, dynamic>? map,
  ) {
    final count = map?['assignedEventCount'];
    if (count != null && (count is! int || count < 0)) {
      throw const FormatException('Ungültiger Spielzuordnungszähler.');
    }
    return GameSuggestionUsage(
      suggestionId: suggestionId,
      assignedEventCount: count as int? ?? 0,
    );
  }
}
