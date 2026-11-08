import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:biocentral/biocentral/bloc/biocentral_plugins_bloc.dart';
import 'package:biocentral/biocentral/bloc/wiki_bloc.dart';
import 'package:biocentral/biocentral/presentation/dialogs/close_project_dialog.dart';
import 'package:biocentral/biocentral/presentation/dialogs/info_dialog.dart';
import 'package:biocentral/biocentral/presentation/dialogs/logs_dialog.dart';
import 'package:biocentral/biocentral/presentation/dialogs/plugin_dialog.dart';
import 'package:biocentral/biocentral/presentation/dialogs/server_config_dialog.dart';
import 'package:biocentral/biocentral/presentation/dialogs/welcome_dialog.dart';
import 'package:biocentral/biocentral/presentation/dialogs/wiki_dialog.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/bloc/theme/theme_bloc.dart';
import 'package:biocentral/sdk/bloc/theme/theme_event.dart';
import 'package:biocentral/sdk/bloc/theme/theme_state.dart';

/// App bar menus Help, Settings, Project and About (replace the former Biocentral tab)
class BiocentralAppBarMenus extends StatefulWidget {
  /// true: icon-only menu buttons with tooltips (narrow layout)
  final bool compact;

  const BiocentralAppBarMenus({super.key, this.compact = false});

  @override
  State<BiocentralAppBarMenus> createState() => _BiocentralAppBarMenusState();
}

class _BiocentralAppBarMenusState extends State<BiocentralAppBarMenus> {
  void openWikiDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return BlocProvider(
          create: (_) => WikiBloc()..add(WikiLoadEvent()),
          child: const WikiDialog(),
        );
      },
    );
  }

  void openPluginDialog() {
    final BiocentralPluginBloc biocentralPluginBloc = BlocProvider.of<BiocentralPluginBloc>(context);

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return BlocProvider.value(
          value: biocentralPluginBloc,
          child: const PluginDialog(),
        );
      },
    );
  }

  void openInfoDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return const InfoDialog();
      },
    );
  }

  void openWelcomeDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return const WelcomeDialog();
      },
    );
  }

  void openLogsDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return const LogsDialog();
      },
    );
  }

  void openServerConfigurationDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return const ServerConfigDialog();
      },
    );
  }

  void openCloseProjectDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return const CloseProjectDialog();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildMenu(
          label: 'Help',
          icon: Icons.help_outline,
          items: [
            MenuItemButton(
              leadingIcon: const Icon(Icons.lightbulb_outline),
              onPressed: openWikiDialog,
              child: const Text('Documentation & tutorials'),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.waving_hand_outlined),
              onPressed: openWelcomeDialog,
              child: const Text('Show welcome dialog'),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.article_outlined),
              onPressed: openLogsDialog,
              child: const Text('Show application logs'),
            ),
          ],
        ),
        _buildMenu(
          label: 'Settings',
          icon: Icons.settings_outlined,
          items: [
            MenuItemButton(
              leadingIcon: const Icon(Icons.dns_outlined),
              onPressed: openServerConfigurationDialog,
              child: const Text('Server configuration'),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.extension_outlined),
              onPressed: openPluginDialog,
              child: const Text('Plugins'),
            ),
            BlocBuilder<ThemeBloc, ThemeState>(
              builder: (context, themeState) {
                return CheckboxMenuButton(
                  value: themeState.isDarkMode,
                  onChanged: (value) => context.read<ThemeBloc>().add(ToggleThemeEvent(value ?? false)),
                  child: const Text('Dark mode'),
                );
              },
            ),
          ],
        ),
        _buildMenu(
          label: 'Project',
          icon: Icons.folder_outlined,
          items: [
            BlocBuilder<BiocentralCommandBloc, BiocentralCommandState>(
              builder: (context, commandState) {
                final bool busy = commandState.isBusy();
                return BiocentralTooltip(
                  message: busy ? 'Cannot close the project while a command is running' : 'Close the current project',
                  child: MenuItemButton(
                    leadingIcon: const Icon(Icons.logout),
                    onPressed: busy ? null : openCloseProjectDialog,
                    child: const Text('Close project'),
                  ),
                );
              },
            ),
          ],
        ),
        if (widget.compact)
          IconButton(
            tooltip: 'About',
            onPressed: openInfoDialog,
            icon: const Icon(Icons.info_outline),
          )
        else
          TextButton.icon(
            onPressed: openInfoDialog,
            icon: const Icon(Icons.info_outline),
            label: const Text('About'),
          ),
      ],
    );
  }

  Widget _buildMenu({required String label, required IconData icon, required List<Widget> items}) {
    return MenuAnchor(
      menuChildren: items,
      builder: (context, controller, child) {
        void toggle() => controller.isOpen ? controller.close() : controller.open();
        if (widget.compact) {
          return IconButton(tooltip: label, onPressed: toggle, icon: Icon(icon));
        }
        return TextButton.icon(
          onPressed: toggle,
          icon: Icon(icon),
          label: Text(label),
        );
      },
    );
  }
}
