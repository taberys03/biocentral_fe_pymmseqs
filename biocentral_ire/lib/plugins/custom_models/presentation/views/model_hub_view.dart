import 'package:biocentral/plugins/custom_models/custom_models_plugin.dart';
import 'package:biocentral/plugins/custom_models/model/prediction_model.dart';
import 'package:biocentral/plugins/custom_models/presentation/views/model_comparison_view.dart';
import 'package:biocentral/plugins/custom_models/presentation/views/model_list_view.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/presentation/animations/biocentral_blinking_animation.dart';
import 'package:biocentral/plugins/proteins/domain/protein_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ModelHubView extends StatefulWidget {
  const ModelHubView({super.key});

  @override
  State<ModelHubView> createState() => _ModelHubViewState();
}

class _ModelHubViewState extends State<ModelHubView> with AutomaticKeepAliveClientMixin, TickerProviderStateMixin {
  final List<PredictionModel> modelsToCompare = [];

  bool _animateComparisonTab = false;

  void onDragStarted() {
    setState(() {
      _animateComparisonTab = true;
    });
  }

  void onDragEnd() {
    setState(() {
      _animateComparisonTab = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        body: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Commands of this tab (IA-04), above the content
            BiocentralCommandToolbar(
              actions: BiocentralCommandActions.forHost(context, CustomModelsPlugin),
              groupOrder: CustomModelsPlugin.toolbarGroups,
            ),
            buildNotSplitHint(),
            // Tab bar at its natural height; only the tab content takes the remaining space
            TabBar(
              labelColor: Theme.of(context).colorScheme.onSurface,
              unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant,
              tabs: [
                const Tab(icon: Icon(Icons.list_alt), text: 'Model List'),
                DragTarget<PredictionModel>(
                  onWillAcceptWithDetails: (dragTargetDetails) => !modelsToCompare.contains(dragTargetDetails.data),
                  onAcceptWithDetails: (dragTargetDetails) {
                    setState(() {
                      modelsToCompare.add(dragTargetDetails.data);
                    });
                  },
                  builder: (context, candidateData, rejectedData) {
                    return buildComparisonTab();
                  },
                ),
              ],
            ),
            const SizedBox(height: BiocentralSpacing.l),
            Expanded(
              child: TabBarView(
                children: [
                  ModelListView(
                    onDragStarted: onDragStarted,
                    onDragEnd: onDragEnd,
                  ),
                  ModelComparisonView(
                    modelsToCompare: modelsToCompare,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Training needs a split column; without one, the hint leads to the Split data dialog
  Widget buildNotSplitHint() {
    final ProteinRepository proteinRepository = context.read<ProteinRepository>();
    return StreamBuilder(
      stream: proteinRepository.databaseStream,
      builder: (context, _) {
        final BiocentralCommandAction? splitAction = BiocentralCommandActions.byId(context, 'split-data');
        if (splitAction == null || proteinRepository.getSetColumns().isNotEmpty) {
          return const SizedBox.shrink();
        }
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
              Flexible(child: Text("Your data isn't split yet", style: BiocentralTypography.helper(context))),
              const SizedBox(width: BiocentralSpacing.s),
              TextButton.icon(
                onPressed: () => splitAction.open(context),
                icon: Icon(splitAction.icon),
                label: Text(splitAction.label),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget buildComparisonTab() {
    final modelComparisonTab = const Tab(icon: Icon(Icons.compare_arrows), text: 'Model Comparison');
    if (_animateComparisonTab) {
      return BiocentralBlinkingAnimation(
        child: modelComparisonTab,
      );
    }
    return modelComparisonTab;
  }

  @override
  bool get wantKeepAlive => true;
}
