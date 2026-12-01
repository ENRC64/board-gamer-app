import '../../../core/models/game_vote_model.dart';

/// Stimmenzahl eines Spiels im Zwischenstand bzw. Ergebnis.
class GameVoteResult {
  const GameVoteResult({
    required this.suggestionId,
    required this.title,
    required this.votes,
  });

  final String suggestionId;
  final String title;
  final int votes;
}

/// Zählt die Zustimmungen je Spiel und sortiert absteigend nach Stimmen;
/// bei Gleichstand alphabetisch nach Titel (dann nach ID) für Stabilität.
List<GameVoteResult> rankGameVotes({
  required Map<String, String> titlesById,
  required Iterable<GameVoteModel> votes,
}) {
  final counts = {for (final id in titlesById.keys) id: 0};
  for (final vote in votes) {
    if (vote.approve && counts.containsKey(vote.suggestionId)) {
      counts[vote.suggestionId] = counts[vote.suggestionId]! + 1;
    }
  }
  return [
    for (final e in counts.entries)
      GameVoteResult(
        suggestionId: e.key,
        title: titlesById[e.key]!,
        votes: e.value,
      ),
  ]..sort((a, b) {
    final byVotes = b.votes.compareTo(a.votes);
    if (byVotes != 0) return byVotes;
    final byTitle = a.title.toLowerCase().compareTo(b.title.toLowerCase());
    return byTitle != 0 ? byTitle : a.suggestionId.compareTo(b.suggestionId);
  });
}
