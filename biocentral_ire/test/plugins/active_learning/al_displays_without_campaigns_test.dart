import 'package:biocentral/plugins/active_learning/bloc/al_hub_bloc.dart';
import 'package:biocentral/plugins/active_learning/domain/al_repository.dart';
import 'package:biocentral/plugins/active_learning/presentation/commands/add_experimental_data_command_display.dart';
import 'package:biocentral/plugins/active_learning/presentation/commands/al_export_campaign_command_display.dart';
import 'package:biocentral/plugins/active_learning/presentation/commands/al_iteration_command_display.dart';
import 'package:biocentral/plugins/proteins/domain/protein_repository.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/domain/biocentral_command_log_repository.dart';
import 'package:event_bus/event_bus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// B7: with no campaign, these three dialogs built a SegmentedButton with zero segments, which threw and left the
/// app unusable until a restart
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpDisplay(WidgetTester tester, Widget display) async {
    final projectRepository = BiocentralProjectRepository('');
    final proteinRepository = ProteinRepository(null);
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<BiocentralProjectRepository>.value(value: projectRepository),
          RepositoryProvider<ProteinRepository>.value(value: proteinRepository),
          RepositoryProvider<BiocentralDatabaseRepository>(
            create: (_) => BiocentralDatabaseRepository(databases: [proteinRepository]),
          ),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (_) => BiocentralCommandBloc(EventBus(), BiocentralCommandLogRepository(projectRepository)),
            ),
            BlocProvider(
              create: (_) => ALHubBloc(projectRepository, ALRepository(projectRepository), proteinRepository),
            ),
          ],
          child: MaterialApp(
            theme: BiocentralStyle.lightTheme,
            home: Scaffold(body: SingleChildScrollView(child: display)),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }

  final Map<String, Widget> displays = {
    'Run iteration': const ALIterationCommandDisplay(),
    'Add lab results': const AddExperimentalDataCommandDisplay(),
    'Export': const ALExportCampaignCommandDisplay(),
  };

  displays.forEach((name, display) {
    testWidgets('$name opens without a campaign and says so', (tester) async {
      await pumpDisplay(tester, display);

      expect(tester.takeException(), isNull);
      expect(find.byWidgetPredicate((widget) => widget is SegmentedButton), findsNothing);
      expect(find.text(HintTexts.noCampaigns), findsWidgets);
    });
  });
}
