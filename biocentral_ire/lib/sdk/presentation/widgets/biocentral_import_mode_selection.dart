import 'package:biocentral_api/biocentral_api.dart';
import 'package:flutter/material.dart';

import 'package:biocentral/sdk/domain/biocentral_database.dart';
import 'package:biocentral/sdk/presentation/widgets/biocentral_discrete_selection.dart';

class BiocentralImportModeSelection extends StatefulWidget {
  final void Function(DatabaseImportMode? value) onChangedCallback;

  final DatabaseImportMode initialValue;

  const BiocentralImportModeSelection({
    required this.onChangedCallback,
    this.initialValue = DatabaseImportMode.defaultMode,
    super.key,
  });

  @override
  State<BiocentralImportModeSelection> createState() => _BiocentralImportModeSelectionState();
}

class _BiocentralImportModeSelectionState extends State<BiocentralImportModeSelection> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return BiocentralDiscreteSelection<DatabaseImportMode>(
      title: 'Import mode:',
      selectableValues: DatabaseImportMode.values,
      displayConversion: (DatabaseImportMode mode) => mode.name.capitalize(),
      // TODO This might be bug prone as it can conflict with the values set in parent widgets
      initialValue: widget.initialValue,
      onChangedCallback: widget.onChangedCallback,
    );
  }
}
