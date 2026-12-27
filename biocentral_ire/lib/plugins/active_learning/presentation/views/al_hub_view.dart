import 'package:biocentral/plugins/active_learning/bloc/al_hub_bloc.dart';
import 'package:biocentral/plugins/active_learning/presentation/views/al_iteration_result_view.dart';
import 'package:biocentral/sdk/presentation/style/biocentral_style.dart';
import 'package:biocentral/plugins/active_learning/active_learning_plugin.dart';
import 'package:biocentral/sdk/presentation/widgets/biocentral_command_toolbar.dart';
import 'package:biocentral/sdk/presentation/style/biocentral_spacing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ALHubView extends StatefulWidget {
  const ALHubView({super.key});

  @override
  State<ALHubView> createState() => _ALHubViewState();
}

class _ALHubViewState extends State<ALHubView> with AutomaticKeepAliveClientMixin {
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return DefaultTabController(
      length: 1,
      child: Scaffold(
        body: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Commands of this tab (IA-04), above the content
            BiocentralCommandToolbar(
              actions: BiocentralCommandActions.forHost(context, ALPlugin),
              groupOrder: ALPlugin.toolbarGroups,
            ),
            Flexible(
              child: TabBar(
                labelColor: Theme.of(context).colorScheme.onSurface,
                unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant,
                tabs: const [
                  Tab(icon: Icon(Icons.list_alt), text: 'Campaigns'),
                ],
              ),
            ),
            BlocBuilder<ALHubBloc, ALHubState>(
              buildWhen: (previous, current) => previous.datasetChangeStatus != current.datasetChangeStatus,
              builder: (context, state) => _buildDatasetChangeBanner(state),
            ),
            const SizedBox(height: BiocentralSpacing.l),
            const Flexible(
              flex: 5,
              child: TabBarView(
                // No swiping between tabs (W3)
                physics: NeverScrollableScrollPhysics(),
                children: [
                  ALIterationResultView(), // TODO
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDatasetChangeBanner(ALHubState state) {
    switch (state.datasetChangeStatus) {
      case ALDatasetChangeStatus.none:
        return const SizedBox.shrink();
      case ALDatasetChangeStatus.suggestionsMissing:
        return const MaterialBanner(
          backgroundColor: BiocentralStyle.alWarningBackgroundColor,
          leading: Icon(Icons.warning_amber_rounded, color: BiocentralStyle.alWarningColor),
          content: Text(
            'Some suggested proteins from the latest iteration are no longer in the loaded dataset. '
            'Consider exporting the campaign before making further changes.',
          ),
          actions: [SizedBox.shrink()],
        );
      case ALDatasetChangeStatus.columnMissing:
        return MaterialBanner(
          backgroundColor: BiocentralStyle.alCriticalBackgroundColor,
          leading: const Icon(Icons.error_outline, color: BiocentralStyle.alCriticalColor),
          content: Text(
            'The target column "${state.selectedCampaign?.columnName}" no longer exists in the loaded dataset. '
            'Further iterations are disabled. Export the campaign and fix your dataset before continuing!',
          ),
          actions: const [SizedBox.shrink()],
        );
    }
  }

  @override
  bool get wantKeepAlive => true;
}
