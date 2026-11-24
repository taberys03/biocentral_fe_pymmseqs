import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:flutter/material.dart';

/// Identity threshold presets (C-01); [custom] shows the slider
enum ClusterThresholdPreset {
  strongest(0.3, '30 % · Strongest separation (Recommended)'),
  balanced(0.5, '50 % · Balanced'),
  nearDuplicates(0.9, '90 % · Only near-duplicates'),
  custom(null, 'Custom');

  final double? threshold;
  final String label;

  const ClusterThresholdPreset(this.threshold, this.label);

  static const ClusterThresholdPreset defaultPreset = ClusterThresholdPreset.strongest;
}

/// Threshold presets with helper text; Custom shows a slider (10–100 %, steps of 5).
/// Used in the Cluster dialog and in step 1 of the Split data dialog
class ClusterThresholdSelection extends StatelessWidget {
  final ClusterThresholdPreset preset;
  final double customThreshold;
  final void Function(ClusterThresholdPreset preset) onPresetChanged;
  final void Function(double threshold) onCustomThresholdChanged;

  /// Shows the "?" tooltip on sequence identity next to the presets
  final bool showHelp;

  const ClusterThresholdSelection({
    required this.preset,
    required this.customThreshold,
    required this.onPresetChanged,
    required this.onCustomThresholdChanged,
    this.showHelp = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: BiocentralDiscreteSelection<ClusterThresholdPreset>(
                title: 'Sequence identity threshold',
                selectableValues: ClusterThresholdPreset.values,
                displayConversion: (preset) => preset.label,
                initialValue: preset,
                onChangedCallback: (value) => onPresetChanged(value ?? ClusterThresholdPreset.defaultPreset),
              ),
            ),
            if (showHelp) const BiocentralHelpIcon(HelpTexts.sequenceIdentityThreshold),
          ],
        ),
        const SizedBox(height: BiocentralSpacing.xs),
        Text(
          'Higher % = more, smaller clusters = weaker separation between training and test data.',
          style: BiocentralTypography.helper(context),
        ),
        if (preset == ClusterThresholdPreset.custom) ...[
          const SizedBox(height: BiocentralSpacing.m),
          Text(
            'Custom threshold: ${(customThreshold * 100).round()} %',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          Slider(
            value: customThreshold,
            min: 0.1,
            divisions: 18,
            label: '${(customThreshold * 100).round()} %',
            onChanged: onCustomThresholdChanged,
          ),
        ],
      ],
    );
  }
}
