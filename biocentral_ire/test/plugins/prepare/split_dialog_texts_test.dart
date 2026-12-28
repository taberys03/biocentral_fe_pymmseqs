import 'package:bio_flutter/bio_flutter.dart';
import 'package:biocentral/biocentral/bloc/biocentral_sidebar_bloc.dart';
import 'package:biocentral/plugins/prepare/presentation/commands/split_data_command_display.dart';
import 'package:biocentral/plugins/proteins/domain/protein_repository.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/domain/biocentral_command_log_repository.dart';
import 'package:event_bus/event_bus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tutorial_system/domain/tutorial_repository.dart';

/// T1-T7: the texts of the split dialog that the usability test asked for
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Protein protein(int i, String cluster) => Protein(
        'X$i',
        sequence: AminoAcidSequence('MSEQ'),
        attributes: CustomAttributes({'CLUSTER_0.3': cluster, 'TARGET': i.isEven ? 'toxin' : 'non-toxin'}),
      );

  /// 40 proteins in 10 clusters, so there are representatives and members
  ProteinRepository clusteredRepository() => ProteinRepository(null)
    ..clearDatabase()
    ..addAllEntities([for (int i = 0; i < 40; i++) protein(i, 'C${i % 10}')]);

  Future<void> pumpDialog(
    WidgetTester tester,
    ProteinRepository repository, {
    String? initialClusterColumn,
  }) async {
    tester.view.physicalSize = const Size(1400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final projectRepository = BiocentralProjectRepository('');
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<ProteinRepository>.value(value: repository),
          RepositoryProvider<BiocentralProjectRepository>.value(value: projectRepository),
          RepositoryProvider(create: (_) => BiocentralDatabaseRepository(databases: [repository])),
          RepositoryProvider(create: (_) => TutorialRepository(GlobalKey<NavigatorState>())),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (_) => BiocentralCommandBloc(EventBus(), BiocentralCommandLogRepository(projectRepository)),
            ),
            BlocProvider(create: (_) => BiocentralSideBarBloc()),
          ],
          child: MaterialApp(
            theme: BiocentralStyle.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: SplitDataCommandDisplay(initialClusterColumn: initialClusterColumn),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets('T7: every grouping option says when to use it', (tester) async {
    await pumpDialog(tester, clusteredRepository());

    expect(find.text('Use this when your data has not been clustered yet.'), findsOneWidget);
    expect(
      find.text('Use this when you clustered before, or your file already brings a cluster column.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Use this only when your proteins are known to be unrelated, or to see how much grouping changes the result.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('T6: the grouping tooltip names training, validation and test', (tester) async {
    await pumpDialog(tester, clusteredRepository());

    expect(
      HelpTexts.grouping.text,
      contains('training (the model learns from it), validation (for tuning) and test (kept back to judge the model)'),
    );
    // The help icon that shows it sits at the heading of the grouping step
    expect(find.text('How should similar proteins be handled?'), findsOneWidget);
    expect(find.byType(BiocentralHelpIcon), findsWidgets);
  });

  group('step 2, opened directly on a cluster column', () {
    testWidgets('T5: the members line says that members follow their representative', (tester) async {
      await pumpDialog(tester, clusteredRepository(), initialClusterColumn: 'CLUSTER_0.3');

      expect(
        find.textContaining('cluster members (only representatives are split; members follow them)'),
        findsOneWidget,
      );
    });

    testWidgets('T2: the members line carries the explanation of cluster members', (tester) async {
      await pumpDialog(tester, clusteredRepository(), initialClusterColumn: 'CLUSTER_0.3');

      final Finder membersLine = find.ancestor(
        of: find.textContaining('cluster members'),
        matching: find.byType(Row),
      );
      expect(
        find.descendant(of: membersLine.first, matching: find.byType(BiocentralHelpIcon)),
        findsOneWidget,
        reason: 'the help icon should sit at the first mention of members',
      );
      expect(HelpTexts.clusterMembers.text, contains('follows its representative into the same set'));
    });

    testWidgets('T2: member rows of the preview are greyed out', (tester) async {
      await pumpDialog(tester, clusteredRepository(), initialClusterColumn: 'CLUSTER_0.3');

      final BuildContext context = tester.element(find.byType(SplitDataCommandDisplay));
      final Color greyed = Theme.of(context).colorScheme.onSurfaceVariant;
      final memberCells = tester.widgetList<Text>(find.text('Member'));
      expect(memberCells, isNotEmpty, reason: 'the preview should contain members');
      for (final cell in memberCells) {
        expect(cell.style?.color, greyed);
      }
      // A protein that is part of the split keeps the normal colour
      final trainingCells = tester.widgetList<Text>(find.text('Training'));
      for (final cell in trainingCells) {
        expect(cell.style?.color, isNot(greyed));
      }
    });

    testWidgets('T3: the leakage check explains itself, as a benchmark', (tester) async {
      await pumpDialog(tester, clusteredRepository(), initialClusterColumn: 'CLUSTER_0.3');

      final Finder header = find.ancestor(of: find.text('Leakage check'), matching: find.byType(Row));
      expect(find.descendant(of: header.first, matching: find.byType(BiocentralHelpIcon)), findsOneWidget);
      // L-01: a high value is a benchmark to beat, not proof that the test says little
      expect(HelpTexts.leakageCheck.text, contains('benchmark your model should beat'));
    });

    testWidgets('T1: the seed is explained where the settings first mention it', (tester) async {
      await pumpDialog(tester, clusteredRepository(), initialClusterColumn: 'CLUSTER_0.3');

      await tester.tap(find.text('Advanced settings'));
      await tester.pumpAndSettle();

      final Finder seedsLine = find.ancestor(
        of: find.textContaining('Seeds to compare:'),
        matching: find.byType(Row),
      );
      expect(find.descendant(of: seedsLine.first, matching: find.byType(BiocentralHelpIcon)), findsOneWidget);
    });

    testWidgets('B2: the die only rolls seeds that were compared', (tester) async {
      await pumpDialog(tester, clusteredRepository(), initialClusterColumn: 'CLUSTER_0.3');

      await tester.tap(find.text('Advanced settings'));
      await tester.pumpAndSettle();

      final Finder seedField = find.widgetWithText(TextField, 'Seed');
      final Finder die = find.widgetWithIcon(IconButton, Icons.casino_outlined);
      final int comparedSeeds = int.parse(
        (tester.widget<Text>(find.textContaining('Seeds to compare:')).data ?? '').split(': ').last,
      );

      // Many rolls, because a single one could land in range by chance
      for (int roll = 0; roll < 40; roll++) {
        await tester.tap(die);
        await tester.pump();
        final int seed = int.parse(tester.widget<TextField>(seedField).controller!.text);
        expect(seed, inInclusiveRange(0, comparedSeeds - 1), reason: 'rolled a seed that is not in the chart');
      }
    });
  });
}
