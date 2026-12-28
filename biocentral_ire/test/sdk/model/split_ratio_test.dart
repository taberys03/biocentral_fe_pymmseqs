import 'package:biocentral/sdk/model/split_set.dart';
import 'package:flutter_test/flutter_test.dart';

/// B10: the sum check of [SplitRatio.fromRecord] allows for floating point, so a valid ratio cannot take the
/// Split data command down in a debug build
void main() {
  group('split ratio sum check', () {
    test('accepts shares that do not sum to exactly 1.0 in floating point', () {
      // 0.85 + 0.075 + 0.075 is 1.0000000000000002, the recommended ratio for a mid-sized dataset
      expect(() => SplitRatio.fromRecord((0.85, 0.075, 0.075)), returnsNormally);
      expect(() => SplitRatio.fromRecord((0.7, 0.15, 0.15)), returnsNormally);
      expect(() => SplitRatio.fromRecord((0.8, 0.1, 0.1)), returnsNormally);
    });

    test('keeps the shares it was given', () {
      expect(SplitRatio.fromRecord((0.85, 0.075, 0.075)).full, (0.85, 0.075, 0.075));
    });

    test('still rejects shares that really do not add up', () {
      expect(() => SplitRatio.fromRecord((0.8, 0.8, 0.8)), throwsA(isA<AssertionError>()));
    });

    test('fills in a missing share', () {
      expect(SplitRatio.fromRecord((0.6, null, null)).full, (0.6, 0.4, 0.0));
    });
  });
}
