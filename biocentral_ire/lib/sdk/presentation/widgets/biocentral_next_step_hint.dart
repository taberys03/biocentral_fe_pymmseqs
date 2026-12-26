import 'package:biocentral/sdk/presentation/style/biocentral_spacing.dart';
import 'package:biocentral/sdk/presentation/style/biocentral_typography.dart';
import 'package:biocentral/sdk/presentation/widgets/biocentral_command_toolbar.dart';
import 'package:flutter/material.dart';

/// One line below a tab's toolbar that names the next step, with a button that opens its form
class BiocentralNextStepHint extends StatelessWidget {
  final String text;
  final BiocentralCommandAction action;

  const BiocentralNextStepHint({required this.text, required this.action, super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(BiocentralSpacing.l, BiocentralSpacing.s, BiocentralSpacing.l, 0),
      child: Row(
        children: [
          Icon(
            Icons.info_outline,
            size: BiocentralSizes.iconSizeSmall,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: BiocentralSpacing.s),
          Flexible(child: Text(text, style: BiocentralTypography.helper(context))),
          const SizedBox(width: BiocentralSpacing.s),
          TextButton.icon(
            onPressed: () => action.open(context),
            icon: Icon(action.icon),
            label: Text(action.label),
          ),
        ],
      ),
    );
  }
}
