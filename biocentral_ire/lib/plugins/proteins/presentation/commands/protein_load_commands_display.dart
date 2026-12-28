import 'package:biocentral/plugins/proteins/bloc/proteins_commands.dart';
import 'package:biocentral/plugins/proteins/domain/protein_repository.dart';
import 'package:biocentral/plugins/proteins/presentation/widgets/replace_data_warning.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/bloc/biocentral_command_availability.dart';
import 'package:biocentral/sdk/presentation/displays/biocentral_database_update_display.dart';
import 'package:biocentral/sdk/presentation/widgets/biocentral_command_widget.dart';
import 'package:biocentral/sdk/presentation/widgets/biocentral_file_path_selection.dart';
import 'package:biocentral/sdk/util/widget_util.dart';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ProteinLoadCommandDisplay extends StatefulWidget {
  const ProteinLoadCommandDisplay({super.key});

  @override
  State<ProteinLoadCommandDisplay> createState() => _ProteinLoadCommandDisplayState();
}

class _ProteinLoadCommandDisplayState extends State<ProteinLoadCommandDisplay> {
  XFile? _result;
  DatabaseImportMode? _pickedImportMode;

  /// Loaded data is never replaced by default; the example proteins of a new project are
  DatabaseImportMode get _importMode =>
      _pickedImportMode ??
      (context.read<ProteinRepository>().hasUserData ? DatabaseImportMode.merge : DatabaseImportMode.overwrite);

  /// Required inputs that are still missing, in form order
  List<String> missingInputs() {
    final List<String> missing = [];
    if (_result == null) {
      missing.add('Select a file first.');
    }
    return missing;
  }

  LoadProteinsFromFileCommand? collectCommand() {
    if (missingInputs().isNotEmpty) {
      return null;
    }
    if (_result != null) {
      return LoadProteinsFromFileCommand(
        biocentralProjectRepository: context.read(),
        proteinRepository: context.read(),
        xFile: _result,
        assetDataset: null,
        importMode: _importMode,
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    // The default import mode depends on the data, which can change while the dialog is open
    return StreamBuilder(
      stream: context.read<ProteinRepository>().databaseStream,
      builder: (context, _) => BiocentralCommandWidget(
        icon: const Icon(Icons.file_open),
        name: 'Load proteins from file',
        description: 'Load new protein data from a file',
        executeButtonLabel: 'Load',
        runningButtonLabel: 'Loading…',
        parameterSelection: buildParameterSelection,
        collectCommand: collectCommand,
        missingInputs: missingInputs,
        visualizeResult: BiocentralCommandWidget.visualizeDatabaseResult,
        commandAvailability: BiocentralCommandAvailability.always(),
      ),
    );
  }

  Widget buildParameterSelection() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          BiocentralFilePathSelection(
            defaultName: _result?.name ?? '/path/to/fasta',
            allowedExtensions: ['fasta', 'faa', 'fa', 'fas', 'fsa'],
            fileSelectedCallback: (xFile, path) => setState(() {
              _result = xFile;
            }),
          ),
          BiocentralImportModeSelection(
            initialValue: _importMode,
            onChangedCallback: (importMode) => setState(() {
              _pickedImportMode = importMode;
            }),
          ),
          if (_importMode == DatabaseImportMode.merge)
            Text(HintTexts.mergeImport, style: BiocentralTypography.helper(context))
          else
            const ReplaceDataWarning(),
          // Nothing is filtered on load, and where similar sequences are handled instead (T8)
          Text(HintTexts.loadRedundancy, style: BiocentralTypography.helper(context)),
        ].withPadding(const Padding(
          padding: EdgeInsetsGeometry.all(8.0),
        )),
      ),
    );
  }
}
