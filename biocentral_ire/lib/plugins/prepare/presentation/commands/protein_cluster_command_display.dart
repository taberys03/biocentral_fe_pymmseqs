import 'package:biocentral/plugins/prepare/presentation/commands/split_data_command_display.dart';
import 'package:biocentral/plugins/prepare/presentation/widgets/cluster_threshold_selection.dart';
import 'package:biocentral/plugins/proteins/bloc/proteins_commands.dart';
import 'package:biocentral/plugins/proteins/domain/protein_repository.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/bloc/biocentral_command_availability.dart';
import 'package:biocentral/sdk/presentation/widgets/biocentral_command_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';

class ProteinClusterCommandDisplay extends StatefulWidget {
  const ProteinClusterCommandDisplay({super.key});

  @override
  State<ProteinClusterCommandDisplay> createState() => _ProteinClusterCommandDisplayState();
}

class _ProteinClusterCommandDisplayState extends State<ProteinClusterCommandDisplay> {
  ClusterThresholdPreset _preset = ClusterThresholdPreset.defaultPreset;
  double _customThreshold = ClusterThresholdPreset.defaultPreset.threshold!;
  DatabaseImportMode _importMode = DatabaseImportMode.defaultMode;

  // Columns of the dataset when the dialog opened, to name the new cluster column
  late final Set<String> _existingColumns = context.read<ProteinRepository>().getAllCustomAttributeKeys();

  double get _sequenceIdentity => _preset.threshold ?? _customThreshold;

  String get _columnName => ClusterProteinsCommand.clusterColumnName(
        threshold: _sequenceIdentity,
        importMode: _importMode,
        existingColumns: _existingColumns,
      );

  String get _baseColumnName => ClusterProteinsCommand.clusterColumnName(
        threshold: _sequenceIdentity,
        importMode: DatabaseImportMode.overwrite,
        existingColumns: _existingColumns,
      );

  ClusterProteinsCommand? collectCommand() {
    return ClusterProteinsCommand(
      biocentralProjectRepository: context.read(),
      proteinRepository: context.read(),
      apiRepository: context.read(),
      sequenceIdentityThreshold: _sequenceIdentity,
      importMode: _importMode,
    );
  }

  Widget buildVisualization(dynamic result) {
    String? svgString;
    try {
      svgString = (result as dynamic)?.chartSvg ?? (result as dynamic)?.output?.chartSvg;
    } catch (_) {}

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (svgString != null && svgString.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: SizedBox(
              height: 250,
              width: double.infinity,
              child: SvgPicture.string(
                svgString,
                fit: BoxFit.contain,
              ),
            ),
          ),
          const Divider(),
        ],
        BiocentralCommandWidget.visualizeDatabaseResult(result),
      ],
    );
  }

  /// "Cluster & split data" and the "Clustering done · Split data" snack bar: opens the split dialog
  /// at step 2 with the new cluster column selected
  static void _openSplit(BuildContext launchContext, BiocentralCommand command) {
    final String columnName = (command as ClusterProteinsCommand).columnName;
    showBiocentralDialog(
      context: launchContext,
      builder: (dialogContext) => BiocentralCommandLaunchContext(
        launchContext: launchContext,
        child: SplitDataCommandDisplay(initialClusterColumn: columnName),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final BiocentralAPIRepository apiRepository = context.read();
    return StreamBuilder(
      initialData: apiRepository.currentHealth,
      stream: apiRepository.healthStatusStream,
      builder: (context, asyncSnapshot) {
        final currentHealth = asyncSnapshot.data ?? [];
        final availability = BiocentralCommandAvailability.fromHealth(currentHealth);
        return BiocentralCommandWidget(
          icon: const Icon(Icons.hub_outlined),
          name: 'Cluster protein sequences',
          description: 'Use pymmseqs to group protein sequences by similarity',
          executeButtonLabel: 'Cluster',
          runningButtonLabel: 'Clustering…',
          parameterSelection: buildParameterSelection,
          collectCommand: collectCommand,
          visualizeResult: BiocentralCommandWidget.visualizeDatabaseResult,
          commandAvailability: availability,
          nextStep: const BiocentralCommandNextStep(
            doneMessage: 'Clustering done',
            actionLabel: 'Split data',
            actionId: 'split-data',
            open: _openSplit,
          ),
          inDialogStart: const BiocentralCommandInDialogStart(
            label: 'Cluster & split data',
            runningLabel: 'Clustering…',
            onSaved: _openSplit,
          ),
        );
      },
    );
  }

  Widget buildParameterSelection() {
    final String columnName = _columnName;
    final bool replacesColumn = _existingColumns.contains(columnName);
    return Padding(
      padding: const EdgeInsets.all(BiocentralSpacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClusterThresholdSelection(
            preset: _preset,
            customThreshold: _customThreshold,
            onPresetChanged: (preset) => setState(() => _preset = preset),
            onCustomThresholdChanged: (value) => setState(() => _customThreshold = value),
          ),
          const SizedBox(height: BiocentralSpacing.l),
          Text(
            '${replacesColumn ? 'Replaces' : 'Adds'} the column $columnName. Nothing else changes.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: BiocentralSpacing.m),
          BiocentralAdvancedSettings(
            changedValues: [
              if (_importMode != DatabaseImportMode.defaultMode) _importModeLabel(_importMode),
            ],
            onReset: () => setState(() => _importMode = DatabaseImportMode.defaultMode),
            children: [
              BiocentralDiscreteSelection<DatabaseImportMode>(
                title: 'If the column already exists',
                selectableValues: DatabaseImportMode.values,
                displayConversion: _importModeLabel,
                initialValue: _importMode,
                onChangedCallback: (mode) => setState(() {
                  _importMode = mode ?? DatabaseImportMode.defaultMode;
                }),
              ),
              const SizedBox(height: BiocentralSpacing.xs),
              Text(
                'Only matters if $_baseColumnName already exists.',
                style: BiocentralTypography.helper(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _importModeLabel(DatabaseImportMode mode) {
    return switch (mode) {
      DatabaseImportMode.overwrite => 'Replace the existing column',
      DatabaseImportMode.merge => 'Keep it and add a new column',
    };
  }
}
