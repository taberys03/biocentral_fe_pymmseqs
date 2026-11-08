import 'package:flutter/material.dart';

import 'package:biocentral/sdk/presentation/style/biocentral_colors.dart';
import 'package:biocentral/sdk/util/logging.dart';

@immutable
class BiocentralLogDisplay extends StatelessWidget {
  final BiocentralLog log;

  const BiocentralLogDisplay({required this.log, super.key});

  @override
  Widget build(BuildContext context) {
    final TextStyle? titleLogStyle = Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold);
    final Widget errorTile = log.error != null
        ? ExpansionTile(
            title: Text('Error', style: titleLogStyle),
            children: [Text(log.error.toString(), style: Theme.of(context).textTheme.bodySmall)],
          )
        : Container();
    final Widget stackTraceTile = log.stackTrace != null
        ? ExpansionTile(
            title: Text('Stack Trace', style: titleLogStyle),
            children: [Text(log.stackTrace.toString(), style: titleLogStyle)],
          )
        : Container();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Card(
        child: ExpansionTile(
          leading: Text(log.getFormatTimeString(), style: titleLogStyle),
          title: Text(
            log.message,
            style: getTextStyleByLog(log, context),
          ),
          children: [errorTile, stackTraceTile],
        ),
      ),
    );
  }

  TextStyle getTextStyleByLog(BiocentralLog log, BuildContext context) {
    return switch (log) {
          BiocentralLogMessage() => Theme.of(context).textTheme.bodySmall?.copyWith(
                color: context.bioColors.success,
                fontWeight: FontWeight.bold,
              ),
          BiocentralLogWarning() => Theme.of(context).textTheme.bodySmall?.copyWith(
                color: context.bioColors.warning,
                fontWeight: FontWeight.bold,
              ),
          BiocentralLogError() => Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.error,
                fontWeight: FontWeight.bold,
              ),
        } ??
        TextStyle(
          color: context.bioColors.success,
          fontWeight: FontWeight.bold,
        );
  }
}
