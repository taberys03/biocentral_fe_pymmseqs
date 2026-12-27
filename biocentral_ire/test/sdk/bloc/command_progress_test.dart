import 'package:biocentral/sdk/bloc/biocentral_command.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  BiocentralCommandProgress progress(String information, {int current = 0, int? total, String? hint, String? unit}) =>
      BiocentralCommandProgress(information: information, current: current, total: total, hint: hint, unit: unit);

  group('countDisplay', () {
    test('shows the unit with the counts', () {
      expect(progress('Embedding..', current: 67, total: 67, unit: 'proteins').countDisplay(), '67/67 proteins');
      expect(progress('Splitting..', current: 3, total: 9).countDisplay(), '3/9');
    });

    test('is null without a count, so no step shows a misleading 0 %', () {
      expect(progress('Running MMseqs2 sequence clustering..').countDisplay(), isNull);
      expect(progress('Loading..', total: 0).countDisplay(), isNull);
    });

    test('keeps the hint of a count without a total', () {
      expect(progress('Training model..', current: 12, hint: 'Epoch').countDisplay(), 'Epoch 12');
    });

    test('formats byte progress', () {
      const downloads = BiocentralCommandProgress(
        information: 'Downloading..',
        current: 1500,
        total: 3000,
        isByteProgress: true,
      );
      expect(downloads.countDisplay(), '1.5 KB / 3.0 KB');
    });
  });

  group('progressSteps', () {
    test('merges updates of the same step and keeps the latest numbers', () {
      var metaData = BiocentralCommandMetaData.initialize();
      for (int i = 1; i <= 3; i++) {
        metaData = metaData.logProgress(progress('Embedding..', current: i, total: 3, unit: 'proteins'));
      }
      metaData = metaData.finish(progress('Finished!', current: 3, total: 3, unit: 'proteins'));

      final steps = metaData.progressSteps();
      expect(steps.map((step) => step.information), ['Embedding..', 'Finished!']);
      expect(steps.first.countDisplay(), '3/3 proteins');
    });

    test('leaves out the initial entry and keeps repeated steps apart', () {
      final metaData = BiocentralCommandMetaData.initialize()
          .logInfo('Clustering..')
          .logInfo('Generating splits..')
          .logInfo('Clustering..');
      expect(metaData.progressLog.first.information, 'Command initialized');
      expect(
        metaData.progressSteps().map((step) => step.information),
        ['Clustering..', 'Generating splits..', 'Clustering..'],
      );
    });

    test('serialization keeps the unit', () {
      final restored = BiocentralCommandProgress.deserialize(
        progress('Embedding..', current: 1, total: 2, unit: 'proteins').serialize(),
      );
      expect(restored.countDisplay(), '1/2 proteins');
    });
  });
}
