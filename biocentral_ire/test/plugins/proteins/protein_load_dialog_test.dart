import 'package:bio_flutter/bio_flutter.dart';
import 'package:biocentral/biocentral/bloc/biocentral_sidebar_bloc.dart';
import 'package:biocentral/plugins/proteins/bloc/protein_database_grid_bloc.dart';
import 'package:biocentral/plugins/proteins/data/asset_protein_datasets.dart';
import 'package:biocentral/plugins/proteins/domain/protein_repository.dart';
import 'package:biocentral/plugins/proteins/presentation/commands/protein_load_asset_dataset_command_display.dart';
import 'package:biocentral/plugins/proteins/presentation/commands/protein_load_commands_display.dart';
import 'package:biocentral/plugins/proteins/presentation/views/protein_hub_view.dart';
import 'package:biocentral/plugins/proteins/protein_plugin.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/domain/biocentral_command_log_repository.dart';
import 'package:event_bus/event_bus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tutorial_system/domain/tutorial_repository.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Protein protein(int i, [Map<String, String> attributes = const {}]) =>
      Protein('X$i', attributes: CustomAttributes(attributes));

  Future<void> pump(WidgetTester tester, ProteinRepository repository, Widget child) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final projectRepository = BiocentralProjectRepository('');
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<ProteinRepository>.value(value: repository),
          RepositoryProvider<BiocentralProjectRepository>.value(value: projectRepository),
          RepositoryProvider(create: (_) => TutorialRepository(GlobalKey<NavigatorState>())),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (_) => BiocentralCommandBloc(EventBus(), BiocentralCommandLogRepository(projectRepository)),
            ),
            BlocProvider(create: (_) => BiocentralSideBarBloc()),
            BlocProvider(create: (_) => ProteinDatabaseGridBloc(repository)),
          ],
          child: MaterialApp(theme: BiocentralStyle.lightTheme, home: Scaffold(body: child)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }

  ProteinRepository loadedRepository() => ProteinRepository(null)
    ..clearDatabase()
    ..addAllEntities([for (int i = 0; i < 1234; i++) protein(i)]);

  const String warning = 'This replaces the 1,234 proteins you have loaded, including their columns.';

  testWidgets('Load file: overwrite without a warning while only the examples are loaded', (tester) async {
    await pump(tester, ProteinRepository(null), const ProteinLoadCommandDisplay());
    final selected = tester.widget<SegmentedButton<DatabaseImportMode?>>(
      find.byWidgetPredicate((w) => w is SegmentedButton),
    );
    expect(selected.selected, {DatabaseImportMode.overwrite});
    expect(find.textContaining('This replaces'), findsNothing);
  });

  testWidgets('Load file: merge by default with loaded data, warning after switching to overwrite', (tester) async {
    await pump(tester, loadedRepository(), const ProteinLoadCommandDisplay());
    expect(find.text(HintTexts.mergeImport), findsOneWidget);
    expect(find.text(warning), findsNothing);
    await tester.tap(find.text('Overwrite'));
    await tester.pump();
    expect(find.text(warning), findsOneWidget);
    expect(find.text(HintTexts.mergeImport), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('T8: the load form says that similar sequences are not removed, in both import modes', (tester) async {
    await pump(tester, loadedRepository(), const ProteinLoadCommandDisplay());
    expect(find.text(HintTexts.loadRedundancy), findsOneWidget);

    await tester.tap(find.text('Overwrite'));
    await tester.pump();
    expect(find.text(HintTexts.loadRedundancy), findsOneWidget);
    expect(HintTexts.loadRedundancy, contains('when you group and split the data'));
  });

  testWidgets('Load example: warns when loaded data is replaced', (tester) async {
    await pump(
      tester,
      loadedRepository(),
      ProteinLoadAssetDatasetCommandDisplay(assetDatasets: AssetProteinDatasetContainer.assetProteinDatasets()),
    );
    expect(find.text(warning), findsOneWidget);
  });

  group('Next step hint in the Data tab', () {
    final splitAction = BiocentralCommandAction(
      id: 'split-data',
      label: 'Split data',
      fullName: 'Split your data',
      runningLabel: 'Splitting…',
      icon: Icons.splitscreen_outlined,
      host: ProteinPlugin,
      group: 'prepare',
      buildDisplay: (_) => const SizedBox.shrink(),
    );
    Widget hub() => BiocentralCommandActions(actions: [splitAction], child: const ProteinHubView());

    testWidgets('appears after an import and disappears once the data is split', (tester) async {
      final repository = ProteinRepository(null);
      await pump(tester, repository, hub());
      expect(find.text(HintTexts.splitNextStep), findsNothing);

      repository
        ..clearDatabase()
        ..addAllEntities([
          protein(1, {'ExtractedDataset': 'a'})
        ])
        ..updateStream();
      await tester.pump();
      await tester.pump();
      expect(find.text(HintTexts.splitNextStep), findsOneWidget);

      repository
        ..addAllEntities([
          protein(1, {'SET': 'Training'})
        ])
        ..updateStream();
      await tester.pump();
      await tester.pump();
      expect(find.text(HintTexts.splitNextStep), findsNothing);
    });
  });
}
