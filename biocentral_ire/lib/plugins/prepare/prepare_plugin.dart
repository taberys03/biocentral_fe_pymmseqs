import 'package:biocentral/plugins/custom_models/custom_models_plugin.dart';
import 'package:biocentral/plugins/prepare/presentation/commands/protein_cluster_command_display.dart';
import 'package:biocentral/plugins/prepare/presentation/commands/split_data_command_display.dart';
import 'package:biocentral/plugins/proteins/protein_plugin.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/presentation/widgets/biocentral_command_view.dart';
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

  @override
  Map<BlocProvider, Bloc> getListeningBlocs(BuildContext context) {
    cancelSubscriptions();
    return {};
  }

  @override
  Widget getScreenView(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: BiocentralSpacing.l),
      child: BiocentralCommandView(commandWidgets: getCommandWidgets()),
    );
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
