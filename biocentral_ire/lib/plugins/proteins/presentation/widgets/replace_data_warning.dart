import 'package:biocentral/plugins/proteins/domain/protein_repository.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Inline warning that an import replaces the loaded proteins. Empty while only the example proteins are loaded
class ReplaceDataWarning extends StatelessWidget {
  const ReplaceDataWarning({super.key});

  @override
  Widget build(BuildContext context) {
    final ProteinRepository repository = context.read<ProteinRepository>();
    if (!repository.hasUserData) {
      return const SizedBox.shrink();
    }
    final Color color = context.bioColors.warning;
    return Row(
      children: [
        Icon(Icons.warning_amber_rounded, size: BiocentralSizes.iconSizeSmall, color: color),
        const SizedBox(width: BiocentralSpacing.s),
        Expanded(
          child: Text(
            HintTexts.replaceData(repository.databaseToList().length),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
