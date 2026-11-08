import 'package:flutter/material.dart';

import 'package:biocentral/sdk/presentation/style/biocentral_spacing.dart';

@immutable
class BiocentralLogContainer extends StatelessWidget {
  final String title;
  final Widget logsWidget;

  const BiocentralLogContainer({required this.title, required this.logsWidget, super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(BiocentralSpacing.s),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(BiocentralRadius.l),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: BiocentralSpacing.s),
          Expanded(child: logsWidget),
        ],
      ),
    );
  }
}
