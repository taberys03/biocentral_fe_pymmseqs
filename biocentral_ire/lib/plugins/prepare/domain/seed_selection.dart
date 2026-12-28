/// Which seed the split uses, chosen from the leakage check of every scanned seed (B1).
///
/// Pure, so it can be tested without the server: [selectMedianSeed] takes the split HBI of each seed and nothing else.
library;

/// The seed the split uses, and why it was chosen
class MedianSeedSelection {
  /// Seed whose split HBI is the median over all scanned seeds
  final int seed;

  /// Split HBI of that seed
  final double value;

  /// How many of the scanned seeds reached that same value, this one included. More than one means the chart shows a
  /// row of equally high bars, and any of them would have been a correct median
  final int sharedBy;

  const MedianSeedSelection({required this.seed, required this.value, required this.sharedBy});
}

/// Two split HBI values count as the same when they differ only in the last bits of a double
bool _sameValue(double a, double b) => (a - b).abs() <= 1e-12;

/// Picks the seed whose split HBI is closest to the median over all scanned seeds. Works for accuracy and for RMSE:
/// a median needs no direction.
///
/// Where several seeds reach that value \u2013 common for accuracy on a small test set, where there are few distinct
/// values \u2013 the one in the middle of the value-sorted order is chosen, so the highlighted bar is the bar a reader
/// would point at as the middle one. Returns null when nothing was scanned
MedianSeedSelection? selectMedianSeed(Map<int, double> seedValues) {
  if (seedValues.isEmpty) return null;

  // Sorted by value, and by seed where values are equal, so the same input always gives the same seed
  final entries = seedValues.entries.toList()
    ..sort((a, b) {
      final byValue = a.value.compareTo(b.value);
      return byValue != 0 ? byValue : a.key.compareTo(b.key);
    });

  final int mid = entries.length ~/ 2;
  final double median = entries.length.isOdd
      ? entries[mid].value
      : (entries[mid - 1].value + entries[mid].value) / 2;

  // Every seed that is equally close to the median, in value-sorted order
  final double closest = entries.map((entry) => (entry.value - median).abs()).reduce((a, b) => a < b ? a : b);
  final List<int> candidates = [
    for (int i = 0; i < entries.length; i++)
      if (_sameValue((entries[i].value - median).abs(), closest)) i,
  ];

  // The candidate closest to the middle of the chart; with two equally central ones, the left of the two
  final double centre = (entries.length - 1) / 2;
  final int chosen = candidates.reduce(
    (a, b) => (a - centre).abs() <= (b - centre).abs() ? a : b,
  );
  final double value = entries[chosen].value;

  return MedianSeedSelection(
    seed: entries[chosen].key,
    value: value,
    sharedBy: entries.where((entry) => _sameValue(entry.value, value)).length,
  );
}
