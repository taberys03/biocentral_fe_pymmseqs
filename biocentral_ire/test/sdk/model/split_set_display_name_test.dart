import 'package:biocentral/sdk/model/split_set.dart';
import 'package:flutter_test/flutter_test.dart';

/// A1/P-02: progress messages name the split method in plain words, not by its enum
void main() {
  test('every split method has a readable name', () {
    for (final method in SplitSetGenerationMethod.values) {
      expect(method.displayName, isNotEmpty);
      expect(method.displayName, isNot(contains('SplitSetGenerationMethod')));
      expect(method.displayName, equals(method.displayName.toLowerCase()));
    }
  });

  test('the names say what happens to the data', () {
    expect(SplitSetGenerationMethod.existingCluster.displayName, 'grouped by an existing clustering');
    expect(SplitSetGenerationMethod.newCluster.displayName, 'grouped by a new clustering');
    expect(SplitSetGenerationMethod.random.displayName, 'random split, no grouping');
  });
}
