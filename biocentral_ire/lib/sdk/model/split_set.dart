import 'dart:math';

enum SplitSet {
  train,
  val,
  test,
  member; // Non-representative cluster sequences

  String get name {
    return switch (this) {
      SplitSet.train => 'Training',
      SplitSet.val => 'Validation',
      SplitSet.test => 'Test',
      SplitSet.member => 'Member',
    };
  }
  bool get isPartition => this != SplitSet.member; 

  /// SET value biotrainer expects: it only recognizes 'train', 'val' and 'pred' and treats every other value
  /// as a test set. Members keep their name (how they are used is still open)
  String get biotrainerName {
    return switch (this) {
      SplitSet.train => 'train',
      SplitSet.val => 'val',
      SplitSet.test => 'test',
      SplitSet.member => name,
    };
  }

  /// Column value -> SET value for biotrainer. Values that are no SplitSet name (e.g. 'train') stay unchanged
  static String? toBiotrainerSet(String? value) {
    if (value == null) {
      return null;
    }
    for (final set in SplitSet.values) {
      if (set.name == value) {
        return set.biotrainerName;
      }
    }
    return value;
  }
}

enum SplitSetGenerationMode { generateNew, subsplitExisting }

enum SplitSetGenerationMethod { random, existingCluster, newCluster }

extension SplitSetGenerationMethodDisplay on SplitSetGenerationMethod {
  /// How the method is named in progress messages, instead of the raw enum name (A1, P-02)
  String get displayName => switch (this) {
        SplitSetGenerationMethod.random => 'random split, no grouping',
        SplitSetGenerationMethod.existingCluster => 'grouped by an existing clustering',
        SplitSetGenerationMethod.newCluster => 'grouped by a new clustering',
      };
}

class SplitRatio {
  final double r1;
  final double? r2;
  final double? r3;

  SplitRatio._({required this.r1, required this.r2, required this.r3});

  factory SplitRatio.defaultForMode(SplitSetGenerationMode mode) {
    return switch (mode) {
      SplitSetGenerationMode.generateNew => SplitRatio._(r1: 0.8, r2: 0.1, r3: 0.1),
      SplitSetGenerationMode.subsplitExisting => SplitRatio._(r1: 0.5, r2: null, r3: null),
    };
  }

  factory SplitRatio.fromRecord((double, double?, double?) ratio) {
    var (r1, r2, r3) = ratio;
    r2 ??= r3;
    r2 ??= 1 - r1;
    r3 ??= 1 - (r1 + r2);
    // A tolerance, not an exact comparison: shares like 0.85/0.075/0.075 do not sum to exactly 1.0 in floating point,
    // and an assert that only fails in debug builds takes the whole Split data command down (B10)
    assert((r1 + r2 + r3 - 1.0).abs() < 1e-9, 'Split shares must add up to 100 %, got $r1 + $r2 + $r3');
    return SplitRatio._(r1: r1, r2: r2, r3: r3);
  }

  /// Recommends a train/val/test ratio for partition units (sequences or cluster representatives).
  /// Smaller datasets get larger evaluation sets, and the test share is raised up to 30%
  /// so that it holds enough test seqs.
  factory SplitRatio.recommendFor(int nUnits, {required int minTest}) {
    double test = switch (nUnits) {
      < 500 => 0.15,
      < 5000 => 0.10,
      < 50000 => 0.075,
      _ => 0.05,
    };
    if (nUnits > 0 && nUnits * test < minTest) {
      test = min(0.3, (minTest / nUnits * 100).ceil() / 100);
    }
    final double val = test;
    return SplitRatio._(r1: 1 - val - test, r2: val, r3: test);
  }

  factory SplitRatio.fromRatio(double ratio) {
    return SplitRatio.fromRecord((ratio, null, null));
  }

  (double, double, double) get full => (r1, r2!, r3!);

  (double, double) get subsplit => (r1, r2 ?? 1 - r1);
}

class SplitResult {
  final Map<String, SplitSet> splits;
  final String newColumnName;

  SplitResult(this.splits, this.newColumnName);

  Map<String, dynamic> serialize() {
    return {
      'splits': splits,
      'newColumnName': newColumnName,
    };
  }
}

class ClusterSplitConfig {
  final String clusterColumnName;
  final int seed;

  const ClusterSplitConfig({
    required this.clusterColumnName,
    this.seed = 42,
  });

  Map<String, dynamic> toJson() => {
    'clusterColumnName': clusterColumnName,
    'seed': seed,
  };

  factory ClusterSplitConfig.fromJson(Map<String, dynamic> json) {
    return ClusterSplitConfig(
      clusterColumnName: json['clusterColumnName'] as String,
      seed: json['seed'] as int? ?? 42,
    );
  }
}
