import 'package:biocentral/sdk/presentation/style/biocentral_spacing.dart';
import 'package:biocentral/sdk/presentation/style/biocentral_typography.dart';
import 'package:flutter/material.dart';

/// Collapsed "Advanced settings" section for expert settings (C-03). The header summarises the values
/// that differ from the defaults, e.g. "Keep existing column"; "Reset to defaults" appears only then
class BiocentralAdvancedSettings extends StatelessWidget {
  final List<Widget> children;

  /// Non-default values, empty if everything is at its default
  final List<String> changedValues;
  final VoidCallback onReset;

  const BiocentralAdvancedSettings({
    required this.children,
    required this.changedValues,
    required this.onReset,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      title: const Text('Advanced settings'),
      subtitle: changedValues.isEmpty
          ? null
          : Text(changedValues.join(' · '), style: BiocentralTypography.helper(context)),
      tilePadding: EdgeInsets.zero,
      // The expanded body is clipped (ClipRect in Expansible); the top padding keeps the floating label
      // of the first field, which sits on the field's top border, inside the visible area
      childrenPadding: const EdgeInsets.only(top: BiocentralSpacing.s, bottom: BiocentralSpacing.s),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      shape: const Border(),
      collapsedShape: const Border(),
      children: [
        ...children,
        if (changedValues.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: BiocentralSpacing.s),
            child: TextButton.icon(
              onPressed: onReset,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reset to defaults'),
            ),
          ),
      ],
    );
  }
}
