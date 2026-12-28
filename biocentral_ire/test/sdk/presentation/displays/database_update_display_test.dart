import 'package:bio_flutter/bio_flutter.dart';
import 'package:biocentral/plugins/proteins/domain/protein_repository.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/presentation/displays/biocentral_database_update_display.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

/// The accept summary: A1 (no overflow), A2 (what the import mode means), A3 (example proteins),
/// A4 ("Accept" set apart from the sentence)
void main() {
  Map<String, Protein> proteins(int count, {Map<String, String> attributes = const {}}) => {
        for (int i = 0; i < count; i++)
          'PROTEIN_$i': Protein('PROTEIN_$i', attributes: CustomAttributes(attributes)),
      };

  /// Renders the summary at the width of the Activity panel, which is a third of the window
  Future<List<String>> pumpSummary(
    WidgetTester tester,
    BiocentralDatabaseUpdate<Protein> update, {
    double windowWidth = 1400,
    bool expandDetails = false,
    ProteinRepository? repository,
  }) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(Size(windowWidth, 900));
    final proteinRepository = repository ?? ProteinRepository(null);
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<ProteinRepository>.value(value: proteinRepository),
          RepositoryProvider<BiocentralDatabaseRepository>(
            create: (_) => BiocentralDatabaseRepository(databases: [proteinRepository]),
          ),
        ],
        child: MaterialApp(
          theme: BiocentralStyle.lightTheme,
          home: Scaffold(
            body: Row(
              children: [
                const Spacer(),
                SizedBox(
                  width: windowWidth * 0.33,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(BiocentralSpacing.l),
                    child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Inspect Result'),
                      child: BiocentralDatabaseUpdateDisplay(update: update),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    if (expandDetails) {
      await tester.tap(find.text('Show details'));
      await tester.pumpAndSettle();
    }
    final List<String> overflows = [];
    for (dynamic error = tester.takeException(); error != null; error = tester.takeException()) {
      overflows.add(error.toString().split('\n').first);
    }
    return overflows;
  }

  /// A split: every protein keeps its data and gets the split column, nothing is deleted
  BiocentralDatabaseUpdate<Protein> splitUpdate({int count = 3924}) => BiocentralDatabaseUpdate(
        result: proteins(count, attributes: const {'SET_EXISTINGCLUSTER': 'train'}),
        toUpdate: proteins(count).keys.toSet(),
        toDelete: const {},
        importMode: DatabaseImportMode.overwrite,
      );

  group('A1: the summary does not overflow', () {
    for (final windowWidth in [1600.0, 1400.0, 1152.0, 1000.0, 800.0]) {
      testWidgets('at a window of $windowWidth, with long column names', (tester) async {
        expect(await pumpSummary(tester, splitUpdate(), windowWidth: windowWidth), isEmpty);
        expect(
          await pumpSummary(tester, splitUpdate(), windowWidth: windowWidth, expandDetails: true),
          isEmpty,
          reason: 'the details table should fit too',
        );
      });
    }
  });

  group('A2: the details say what happens to the loaded data', () {
    testWidgets('a split that only adds a column does not say "overwrite"', (tester) async {
      await pumpSummary(tester, splitUpdate(), expandDetails: true);

      expect(find.text('overwrite'), findsNothing);
      expect(find.text('Effect on your loaded data'), findsOneWidget);
      expect(find.text('Kept, nothing is replaced'), findsOneWidget);
    });

    testWidgets('replacing the data says so', (tester) async {
      final repository = ProteinRepository(null)..addAllEntities(proteins(10).values);
      await pumpSummary(
        tester,
        BiocentralDatabaseUpdate(
          result: proteins(5),
          toUpdate: const {},
          toDelete: proteins(10).keys.toSet(),
          importMode: DatabaseImportMode.overwrite,
        ),
        expandDetails: true,
        repository: repository,
      );

      expect(find.text('Replaced by the new data'), findsOneWidget);
    });

    testWidgets('merging says that the new values win', (tester) async {
      await pumpSummary(
        tester,
        BiocentralDatabaseUpdate(
          result: proteins(5),
          toUpdate: proteins(2).keys.toSet(),
          toDelete: const {},
          importMode: DatabaseImportMode.merge,
        ),
        expandDetails: true,
      );

      expect(find.text('Kept; for columns in both, the new values win'), findsOneWidget);
    });
  });

  group('A3: replacing the example proteins is not a deletion', () {
    testWidgets('names them instead of counting deletions', (tester) async {
      final repository = ProteinRepository(null);
      await pumpSummary(
        tester,
        BiocentralDatabaseUpdate(
          result: proteins(3924),
          toUpdate: const {},
          toDelete: ProteinRepository.exampleProteinIDs,
          importMode: DatabaseImportMode.overwrite,
        ),
        repository: repository,
      );

      expect(find.text('Replaces the 4 example proteins your project started with'), findsOneWidget);
      expect(find.text('Deletes 4 proteins'), findsNothing);
    });

    testWidgets('own data is still reported as deleted', (tester) async {
      final repository = ProteinRepository(null)..addAllEntities(proteins(10).values);
      await pumpSummary(
        tester,
        BiocentralDatabaseUpdate(
          result: proteins(5),
          toUpdate: const {},
          toDelete: {'PROTEIN_1', 'PROTEIN_2'},
          importMode: DatabaseImportMode.overwrite,
        ),
        repository: repository,
      );

      expect(find.text('Deletes 2 proteins'), findsOneWidget);
    });

    testWidgets('a mix of example and own data counts as a deletion', (tester) async {
      final repository = ProteinRepository(null)..addAllEntities(proteins(10).values);
      await pumpSummary(
        tester,
        BiocentralDatabaseUpdate(
          result: proteins(5),
          toUpdate: const {},
          toDelete: {...ProteinRepository.exampleProteinIDs, 'PROTEIN_1'},
          importMode: DatabaseImportMode.overwrite,
        ),
        repository: repository,
      );

      expect(find.text('Deletes 5 proteins'), findsOneWidget);
    });
  });

  group('A4: Accept is set apart as the button', () {
    testWidgets('the heading marks it in italics', (tester) async {
      await pumpSummary(tester, splitUpdate());

      final heading = tester.widget<Text>(
        find.byWidgetPredicate(
          (widget) => widget is Text && widget.textSpan?.toPlainText() == 'What Accept will change:',
        ),
      );
      final TextSpan accept = (heading.textSpan! as TextSpan)
          .children!
          .whereType<TextSpan>()
          .firstWhere((span) => span.text == 'Accept');
      expect(accept.style?.fontStyle, FontStyle.italic);
    });

    testWidgets('it is not in the primary colour, which means "clickable" elsewhere', (tester) async {
      await pumpSummary(tester, splitUpdate());

      final BuildContext context = tester.element(find.byType(BiocentralDatabaseUpdateDisplay));
      final heading = tester.widget<Text>(
        find.byWidgetPredicate(
          (widget) => widget is Text && widget.textSpan?.toPlainText() == 'What Accept will change:',
        ),
      );
      final TextSpan accept = (heading.textSpan! as TextSpan)
          .children!
          .whereType<TextSpan>()
          .firstWhere((span) => span.text == 'Accept');
      expect(accept.style?.color, isNot(Theme.of(context).colorScheme.primary));
    });
  });
}
