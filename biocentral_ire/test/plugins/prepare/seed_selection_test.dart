import 'package:biocentral/plugins/prepare/domain/seed_selection.dart';
import 'package:flutter_test/flutter_test.dart';

/// B1: a participant saw seed 16 selected where seed 24 looked like the median. These tests pin down what the
/// selection does, before the chart says anything about it
void main() {
  group('median seed', () {
    test('nothing scanned, nothing chosen', () {
      expect(selectMedianSeed({}), isNull);
    });

    test('a single seed is its own median', () {
      final selection = selectMedianSeed({7: 0.42})!;
      expect(selection.seed, 7);
      expect(selection.value, 0.42);
      expect(selection.sharedBy, 1);
    });

    test('odd count: the middle value', () {
      // Seed order is deliberately not value order
      final selection = selectMedianSeed({0: 0.9, 1: 0.1, 2: 0.5})!;
      expect(selection.seed, 2);
      expect(selection.value, 0.5);
    });

    test('even count: the seed closest to the mean of the two middle values', () {
      final selection = selectMedianSeed({0: 0.1, 1: 0.4, 2: 0.6, 3: 0.95})!;
      // Median is 0.5; 0.4 and 0.6 are equally close, and 0.4 is the left of the two
      expect(selection.seed, 1);
    });

    test('works for RMSE too, where lower is better', () {
      final selection = selectMedianSeed({0: 3.0, 1: 1.0, 2: 2.0})!;
      expect(selection.seed, 2);
      expect(selection.value, 2.0);
    });

    test('ties: the middle of the equal bars is chosen, not the first scanned', () {
      // Five seeds share the median value. Sorted by value they sit at positions 1..5 of 7, so the middle bar of the
      // chart is seed 30 \u2013 the old selection took seed 10, the first in scan order
      final selection = selectMedianSeed({
        0: 0.1,
        10: 0.5,
        20: 0.5,
        30: 0.5,
        40: 0.5,
        50: 0.5,
        60: 0.9,
      })!;
      expect(selection.seed, 30);
      expect(selection.sharedBy, 5);
    });

    test('all seeds equal: the middle one, and the caption can say they all tie', () {
      final selection = selectMedianSeed({0: 0.8, 1: 0.8, 2: 0.8, 3: 0.8, 4: 0.8})!;
      expect(selection.seed, 2);
      expect(selection.sharedBy, 5);
    });

    test('sharedBy counts only seeds with the chosen value', () {
      final selection = selectMedianSeed({0: 0.2, 1: 0.5, 2: 0.5, 3: 0.8})!;
      expect(selection.sharedBy, 2);
    });

    test('the same input always gives the same seed', () {
      final first = selectMedianSeed({5: 0.5, 3: 0.5, 9: 0.5, 1: 0.2, 7: 0.9})!;
      final second = selectMedianSeed({9: 0.5, 1: 0.2, 7: 0.9, 3: 0.5, 5: 0.5})!;
      expect(first.seed, second.seed);
    });

    test('a scan of 30 seeds with distinct values picks a truly central one', () {
      final values = {for (int seed = 0; seed < 30; seed++) seed: seed * 0.01};
      final selection = selectMedianSeed(values)!;
      // 0.00 .. 0.29, median 0.145; seeds 14 and 15 are equally close, 14 is the left of the two
      expect(selection.seed, 14);
      expect(selection.sharedBy, 1);
    });
  });
}
