import 'package:biocentral/sdk/domain/biocentral_api_repository.dart';
import 'package:biocentral/sdk/presentation/style/biocentral_colors.dart';
import 'package:biocentral/sdk/presentation/widgets/biocentral_tooltip.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Connection state of the Biocentral server. Connected and not connected differ in the shape of the icon, not only
/// in its colour, so the state can also be read without the label and without hovering (B8)
class BiocentralAPIConnectivityWidget extends StatelessWidget {
  /// false: only the icon, because the window is too narrow for the label (B8). The state stays in the tooltip
  final bool showLabel;

  const BiocentralAPIConnectivityWidget({super.key, this.showLabel = true});

  @override
  Widget build(BuildContext context) {
    final apiRepository = context.read<BiocentralAPIRepository>();

    return StreamBuilder(
      initialData: apiRepository.currentHealth,
      stream: apiRepository.healthStatusStream,
      builder: (context, snapshot) {
        final healthStatusList = snapshot.data ?? [];
        final connectionStatusAny = healthStatusList.isEmpty ? false : healthStatusList.any((health) => health.healthy);
        final connectionColor =
            connectionStatusAny == true ? context.bioColors.success : Theme.of(context).colorScheme.error;
        final connectionMessage = connectionStatusAny == true ? 'Connected!' : 'Not connected';
        // The summary comes first, so nothing is lost when the label is hidden
        String tooltipMessage = 'Biocentral API - $connectionMessage\n\nConnection Status: \n\n';
        for (final healthStatus in healthStatusList) {
          tooltipMessage += '${healthStatus.url}: ${healthStatus.healthy ? 'Connected' : 'Not connected'}';
          tooltipMessage += healthStatus.version != null ? ' (v${healthStatus.version})' : '';
          tooltipMessage += '\n';
        }
        final Widget icon = Icon(
          connectionStatusAny == true ? Icons.cloud_done : Icons.cloud_off,
          color: connectionColor,
          size: showLabel ? 14 : 18,
          semanticLabel: 'Biocentral API - $connectionMessage',
        );
        return BiocentralTooltip(
          message: tooltipMessage,
          child: showLabel
              ? Row(
                  children: [
                    icon,
                    const SizedBox(
                      width: 4,
                    ),
                    Text(
                      'Biocentral API - $connectionMessage',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                )
              : icon,
        );
      },
    );
  }
}
