import 'package:biocentral/plugins/active_learning/bloc/al_commands.dart';
import 'package:biocentral/plugins/active_learning/bloc/al_hub_bloc.dart';
import 'package:biocentral/plugins/active_learning/domain/al_repository.dart';
import 'package:biocentral/plugins/active_learning/model/al_campaign.dart';
import 'package:biocentral/plugins/active_learning/presentation/commands/add_experimental_data_command_display.dart';
import 'package:biocentral/plugins/active_learning/presentation/commands/al_export_campaign_command_display.dart';
import 'package:biocentral/plugins/active_learning/presentation/commands/al_import_campaign_command_display.dart';
import 'package:biocentral/plugins/active_learning/presentation/commands/al_iteration_command_display.dart';
import 'package:biocentral/plugins/active_learning/presentation/commands/new_al_campaign_command_display.dart';
import 'package:biocentral/plugins/active_learning/presentation/views/al_hub_view.dart';
import 'package:biocentral/plugins/embeddings/model/embeddings_column_wizard.dart';
import 'package:biocentral/plugins/proteins/domain/protein_repository.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/data/biocentral_python_companion.dart';
import 'package:biocentral/sdk/plugin/biocentral_plugin_directory.dart';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Plugin for integrating Active Learning functionality into the Biocentral platform.
class ALPlugin extends BiocentralPlugin
    with BiocentralDatabasePluginMixin<ALRepository>, BiocentralColumnWizardPluginMixin {
  /// Creates a new [ALPlugin] instance.
  ALPlugin(super.eventBus);

  @override
  String get typeName => 'ALPlugin';

  @override
  String getShortDescription() {
    return 'Perform experiments on sparse data using active learning';
  }

  @override
  ALRepository createListeningDatabase(
    BiocentralProjectRepository projectRepository,
    BiocentralPythonCompanion companion,
  ) {
    final repository = ALRepository(projectRepository);
    return repository;
  }

  @override
  List<Widget> getCommandWidgets() {
    return [
      const NewALCampaignCommandDisplay(),
      const AddExperimentalDataCommandDisplay(),
      const ALIterationCommandDisplay(),
      const ALExportCampaignCommandDisplay(),
      const ALImportCampaignCommandDisplay(),
    ];
  }

  /// Toolbar groups of the Active Learning tab, in display order
  static const List<String> toolbarGroups = ['campaign', 'iterate', 'file'];

  @override
  List<BiocentralCommandAction> getCommandActions() {
    return [
      BiocentralCommandAction(
        id: 'new-campaign',
        label: 'New campaign',
        fullName: 'Start a new active learning campaign',
        runningLabel: 'Starting…',
        icon: Icons.model_training_outlined,
        host: ALPlugin,
        group: 'campaign',
        pinned: true,
        buildDisplay: (_) => const NewALCampaignCommandDisplay(),
      ),
      BiocentralCommandAction(
        id: 'run-iteration',
        label: 'Run iteration',
        fullName: 'Run new active learning iteration',
        runningLabel: 'Running…',
        icon: Icons.newspaper,
        host: ALPlugin,
        group: 'iterate',
        pinned: true,
        buildDisplay: (_) => const ALIterationCommandDisplay(),
      ),
      BiocentralCommandAction(
        id: 'add-lab-results',
        label: 'Add lab results',
        fullName: 'Add experimental data to campaign',
        runningLabel: 'Adding…',
        icon: Icons.new_label,
        host: ALPlugin,
        group: 'iterate',
        buildDisplay: (_) => const AddExperimentalDataCommandDisplay(),
      ),
      BiocentralCommandAction(
        id: 'export-campaign',
        label: 'Export',
        fullName: 'Export campaign',
        runningLabel: 'Exporting…',
        icon: Icons.save,
        host: ALPlugin,
        group: 'file',
        buildDisplay: (_) => const ALExportCampaignCommandDisplay(),
      ),
      BiocentralCommandAction(
        id: 'import-campaign',
        label: 'Import',
        fullName: 'Import campaign',
        runningLabel: 'Importing…',
        icon: Icons.file_open,
        host: ALPlugin,
        group: 'file',
        buildDisplay: (_) => const ALImportCampaignCommandDisplay(),
      ),
    ];
  }

  @override
  Map<BlocProvider, Bloc> getListeningBlocs(BuildContext context) {
    cancelSubscriptions();

    final alHubBloc = ALHubBloc(
      getBiocentralProjectRepository(context),
      getDatabase(context),
      context.read<ProteinRepository>(),
    );

    return {
      BlocProvider<ALHubBloc>.value(
        value: alHubBloc,
      ): alHubBloc,
    };
  }

  @override
  Widget getScreenView(BuildContext context) {
    return const ALHubView();
  }

  @override
  Widget getIcon() {
    return const Icon(Icons.calculate_outlined);
  }

  @override
  String getTabTooltip() => 'Let a model suggest which proteins to test in the lab next.';

  @override
  Widget getTab() {
    return Tab(text: 'Active Learning', icon: getIcon());
  }

  @override
  Map<ColumnWizardFactory<ColumnWizard>, Widget Function(ColumnWizard)?> createColumnWizardFactories() {
    return {EmbeddingsColumnWizardFactory(): null};
  }

  @override
  List<BiocentralPluginDirectory> getPluginDirectories() {
    return [
      BiocentralPluginDirectory(
        path: 'active_learning',
        saveType: ALCampaign,
        createDirectoryLoadingEvents: (
          List<XFile> scannedFiles,
          Map<String, List<XFile>> scannedSubDirectories,
        ) {
          final List<void Function(BuildContext)> loadingFunctions = [];
          for (final scannedFile in scannedFiles) {
            if (scannedFile.name.contains('al_results.') && scannedFile.extension == 'json') {
              void loadingFunction(context) => getBiocentralCommandBloc(context).add(
                    BiocentralCommandExecuteEvent(
                      command: LoadALDatabaseCommand(
                        projectRepository: getBiocentralProjectRepository(context),
                        alRepository: getDatabase(context),
                        alDBFile: scannedFile,
                        importMode: DatabaseImportMode.overwrite,
                      ),
                      visualizeResult: null,
                      autoAccept: true,
                    ),
                  );
              loadingFunctions.add(loadingFunction);
            }
          }
          return loadingFunctions;
        },
      ),
    ];
  }
}
