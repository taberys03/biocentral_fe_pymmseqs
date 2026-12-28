import 'package:biocentral/plugins/custom_models/bloc/models_commands.dart';
import 'package:biocentral/sdk/model/split_set.dart';
import 'package:flutter_test/flutter_test.dart';

/// T10: the split column is named after the split ("SET_80_10_10"), not after the generation method
/// ("SET_EXISTINGCLUSTER"), and keeps the "SET" prefix that getSetColumns and hasSplitData look for
void main() {
  String nameForRatio(SplitRatio ratio, {Set<String> existing = const {}}) =>
      SplitDataCommand.splitColumnName(ratio: ratio, existingColumns: existing);

  String nameFor((double, double?, double?) ratio, {Set<String> existing = const {}}) =>
      nameForRatio(SplitRatio.fromRecord(ratio), existing: existing);

  group('split column name', () {
    test('is named after the ratio of the split', () {
      expect(nameFor((0.8, 0.1, 0.1)), 'SET_80_10_10');
      expect(nameFor((0.7, 0.15, 0.15)), 'SET_70_15_15');
    });

    test('keeps the SET prefix, so the split is still detected by name', () {
      expect(nameFor((0.8, 0.1, 0.1)).toLowerCase(), contains('set'));
    });

    test('keeps fractional shares instead of rounding them away', () {
      // The recommended ratio for a mid-sized dataset is 85/7.5/7.5, and it reaches the command unrounded
      expect(nameForRatio(SplitRatio.recommendFor(10000, minTest: 1)), 'SET_85_7.5_7.5');
    });

    test('adds a numbered column instead of replacing an existing split', () {
      expect(nameFor((0.8, 0.1, 0.1), existing: {'SET_80_10_10'}), 'SET_80_10_10 (2)');
      expect(
        nameFor((0.8, 0.1, 0.1), existing: {'SET_80_10_10', 'SET_80_10_10 (2)'}),
        'SET_80_10_10 (3)',
      );
    });

    test('a different ratio is its own column, not a numbered one', () {
      expect(nameFor((0.7, 0.15, 0.15), existing: {'SET_80_10_10'}), 'SET_70_15_15');
    });
  });
}
