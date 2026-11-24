import 'package:biocentral/plugins/proteins/presentation/views/protein_database_view.dart';
import 'package:biocentral/plugins/proteins/protein_plugin.dart';
import 'package:biocentral/sdk/presentation/style/biocentral_spacing.dart';
import 'package:biocentral/sdk/presentation/widgets/biocentral_command_toolbar.dart';
import 'package:flutter/material.dart';

import 'package:biocentral/plugins/proteins/presentation/views/protein_insights_view.dart';

class ProteinHubView extends StatefulWidget {
  const ProteinHubView({super.key});

  @override
  State<ProteinHubView> createState() => _ProteinHubViewState();
}

class _ProteinHubViewState extends State<ProteinHubView> with AutomaticKeepAliveClientMixin {
  final GlobalKey<ProteinDatabaseViewState> _proteinDatabaseViewState = GlobalKey<ProteinDatabaseViewState>();

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Commands of this tab (IA-04), above the content
            BiocentralCommandToolbar(
              actions: BiocentralCommandActions.forHost(context, ProteinPlugin),
              groupOrder: ProteinPlugin.toolbarGroups,
            ),
            TabBar(
              labelColor: Theme.of(context).colorScheme.onSurface,
              unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant,
              tabs: const [
                Tab(icon: Icon(Icons.list_alt), text: 'Database'),
                Tab(icon: Icon(Icons.auto_graph), text: 'Insights'),
              ],
            ),
            const SizedBox(height: BiocentralSpacing.l),
            Expanded(
              child: TabBarView(
                children: [
                  ProteinDatabaseView(key: _proteinDatabaseViewState, onProteinSelected: (protein) => null), // TODO
                  const ProteinInsightsView(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}
