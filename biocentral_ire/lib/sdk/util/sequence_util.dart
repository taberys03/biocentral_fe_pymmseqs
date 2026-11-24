/// One id per distinct sequence, for server calls that reject duplicate sequences (e.g. clustering).
/// Datasets like Exo-Tox contain identical sequences under different ids; those always belong to the same
/// cluster, so only the first id is sent and the others are added back to its cluster afterwards
final class UniqueSequences {
  /// Representative id -> sequence, without duplicate sequences
  final Map<String, String> sequences;

  /// Representative id -> the other ids with the same sequence
  final Map<String, List<String>> _duplicates;

  UniqueSequences._(this.sequences, this._duplicates);

  factory UniqueSequences.of(Map<String, String> sequences) {
    final Map<String, String> representativeBySequence = {};
    final Map<String, List<String>> duplicates = {};
    for (final MapEntry(key: id, value: sequence) in sequences.entries) {
      final representative = representativeBySequence.putIfAbsent(sequence, () => id);
      if (representative != id) {
        duplicates.putIfAbsent(representative, () => []).add(id);
      }
    }
    return UniqueSequences._(
      representativeBySequence.map((sequence, id) => MapEntry(id, sequence)),
      duplicates,
    );
  }

  int get duplicateCount => _duplicates.values.fold(0, (sum, ids) => sum + ids.length);

  /// Adds the duplicate ids to the cluster of their representative
  Map<String, List<String>> expandClusters(Map<String, List<String>> clusters) {
    if (_duplicates.isEmpty) {
      return clusters;
    }
    return clusters.map(
      (clusterId, memberIds) => MapEntry(clusterId, [
        for (final memberId in memberIds) ...[memberId, ...?_duplicates[memberId]],
      ]),
    );
  }
}
