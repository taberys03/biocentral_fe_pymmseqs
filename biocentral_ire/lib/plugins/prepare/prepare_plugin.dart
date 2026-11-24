import 'package:biocentral/plugins/custom_models/custom_models_plugin.dart';
import 'package:biocentral/plugins/prepare/presentation/commands/protein_cluster_command_display.dart';
import 'package:biocentral/plugins/prepare/presentation/commands/split_data_command_display.dart';
import 'package:biocentral/plugins/proteins/protein_plugin.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Prepares data for training: group similar proteins (cluster) and split the data
class PreparePlugin extends BiocentralPlugin {
  PreparePlugin(super.eventBus);

  @override
  String get typeName => 'PreparePlugin';

  @override
  String getShortDescription() {
    return 'Group similar proteins and split your data for training';
  }

  @override
  Set<Type> getDependencies() {
    return {ProteinPlugin, CustomModelsPlugin};
  }

  @override
  List<Widget> getCommandWidgets() {
    return [
      const ProteinClusterCommandDisplay(),
      const SplitDataCommandDisplay(),
    ];
  }

  /// No own tab (IA-04): Cluster and Split are part of the Data tab's toolbar
  @override
  bool get hasTab => false;

  @override
  List<BiocentralCommandAction> getCommandActions() {
    return [
      BiocentralCommandAction(
        id: 'cluster',
        label: 'Cluster',
        fullName: 'Cluster protein sequences',
        runningLabel: 'Clustering…',
        icon: Icons.hub_outlined,
        host: ProteinPlugin,
        group: 'prepare',
        pinned: true,
        buildDisplay: (_) => const ProteinClusterCommandDisplay(),
      ),
      BiocentralCommandAction(
        id: 'split-data',
        label: 'Split data',
        fullName: 'Split your data',
        runningLabel: 'Splitting…',
        icon: Icons.splitscreen_outlined,
        host: ProteinPlugin,
        group: 'prepare',
        pinned: true,
        buildDisplay: (_) => const SplitDataCommandDisplay(),
      ),
    ];
  }

  @override
  Map<BlocProvider, Bloc> getListeningBlocs(BuildContext context) {
    cancelSubscriptions();
    return {};
  }

  @override
  Widget getScreenView(BuildContext context) {
    return const SizedBox.shrink(); // Not shown, see [hasTab]
  }

  @override
  Widget getIcon() {
    return const Icon(Icons.call_split);
  }

  @override
  Widget getTab() {
    return Tab(text: 'Prepare', icon: getIcon());
  }
}
