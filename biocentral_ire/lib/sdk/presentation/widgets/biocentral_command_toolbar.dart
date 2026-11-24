import 'dart:math' as math;

import 'package:biocentral/sdk/bloc/biocentral_command_bloc.dart';
import 'package:biocentral/sdk/presentation/dialogs/biocentral_dialog.dart';
import 'package:biocentral/sdk/presentation/style/biocentral_spacing.dart';
import 'package:biocentral/sdk/presentation/widgets/biocentral_tooltip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// One command in a tab's toolbar. Clicking it opens the command's form ([buildDisplay]) in a dialog
class BiocentralCommandAction {
  final String id;

  /// Short, complete label, without "…"
  final String label;

  /// Must equal the `name` of the command widget: it is the tooltip, the dialog title,
  /// and identifies the running command (R-06)
  final String fullName;

  /// Label while the command runs, e.g. 'Clustering…'
  final String runningLabel;
  final IconData icon;

  /// Plugin whose tab shows this action
  final Type host;

  /// Actions of the same group sit next to each other; groups are separated by dividers
  final String group;

  /// Stays visible on narrow windows instead of moving into "More"
  final bool pinned;
  final WidgetBuilder buildDisplay;

  const BiocentralCommandAction({
    required this.id,
    required this.label,
    required this.fullName,
    required this.runningLabel,
    required this.icon,
    required this.host,
    required this.group,
    required this.buildDisplay,
    this.pinned = false,
  });

  /// Opens the form in a dialog. [context] (e.g. the toolbar button) outlives the dialog and is used for
  /// follow-up actions such as the next-step snack bar
  void open(BuildContext context) {
    showBiocentralDialog(
      context: context,
      builder: (dialogContext) => BiocentralCommandLaunchContext(
        launchContext: context,
        child: buildDisplay(dialogContext),
      ),
    );
  }
}

/// The context a command dialog was opened from. The dialog's own context is gone once it closes,
/// so actions offered after the command finished (e.g. "Split data" after clustering) use this one
class BiocentralCommandLaunchContext extends InheritedWidget {
  final BuildContext launchContext;

  const BiocentralCommandLaunchContext({required this.launchContext, required super.child, super.key});

  static BuildContext? maybeOf(BuildContext context) {
    return context.getInheritedWidgetOfExactType<BiocentralCommandLaunchContext>()?.launchContext;
  }

  @override
  bool updateShouldNotify(BiocentralCommandLaunchContext oldWidget) => false;
}

/// The toolbar actions of all active plugins
class BiocentralCommandActions extends InheritedWidget {
  final List<BiocentralCommandAction> actions;

  const BiocentralCommandActions({required this.actions, required super.child, super.key});

  static List<BiocentralCommandAction> of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<BiocentralCommandActions>()?.actions ?? const [];
  }

  static List<BiocentralCommandAction> forHost(BuildContext context, Type host) {
    return of(context).where((action) => action.host == host).toList();
  }

  static BiocentralCommandAction? byId(BuildContext context, String id) {
    return of(context).where((action) => action.id == id).firstOrNull;
  }

  @override
  bool updateShouldNotify(BiocentralCommandActions oldWidget) => actions != oldWidget.actions;
}

/// One row of command buttons above a tab's content, grouped in [groupOrder] and separated by dividers.
/// All buttons have the same style (icon + label); none is emphasized.
/// The row never wraps: on narrow windows, actions that are not pinned move into a "More" menu, last first
class BiocentralCommandToolbar extends StatelessWidget {
  final List<BiocentralCommandAction> actions;
  final List<String> groupOrder;

  const BiocentralCommandToolbar({required this.actions, required this.groupOrder, super.key});

  static const double _dividerWidth = BiocentralSpacing.l + 1;

  List<BiocentralCommandAction> _sorted() {
    int groupIndex(BiocentralCommandAction action) {
      final index = groupOrder.indexOf(action.group);
      return index < 0 ? groupOrder.length : index;
    }

    final indexed = actions.indexed.toList()
      ..sort((a, b) {
        final byGroup = groupIndex(a.$2).compareTo(groupIndex(b.$2));
        return byGroup != 0 ? byGroup : a.$1.compareTo(b.$1);
      });
    return indexed.map((entry) => entry.$2).toList();
  }

  /// Width of a text button with icon, label and the button padding of Material 3
  double _buttonWidth(BuildContext context, BiocentralCommandAction action) {
    final TextStyle? style = Theme.of(context).textTheme.labelLarge;
    double textWidth(String text) {
      final painter = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
      return painter.width;
    }

    return math.max(textWidth(action.label), textWidth(action.runningLabel)) +
        BiocentralSizes.iconSize +
        BiocentralSpacing.s +
        BiocentralSpacing.m +
        BiocentralSpacing.l;
  }

  double _rowWidth(BuildContext context, List<BiocentralCommandAction> visible, {required bool withMore}) {
    double width = 0;
    String? group;
    for (final action in visible) {
      if (group != null && action.group != group) {
        width += _dividerWidth;
      } else if (group != null) {
        width += BiocentralSpacing.s;
      }
      width += _buttonWidth(context, action);
      group = action.group;
    }
    if (withMore) {
      width += _dividerWidth + _buttonWidth(context, _moreAction);
    }
    return width;
  }

  static final _moreAction = BiocentralCommandAction(
    id: 'more',
    label: 'More',
    fullName: 'More',
    runningLabel: 'More',
    icon: Icons.more_horiz,
    host: Object,
    group: '',
    buildDisplay: (_) => const SizedBox.shrink(),
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(BiocentralSpacing.l, BiocentralSpacing.s, BiocentralSpacing.l, 0),
      child: _buildRow(context),
    );
  }

  Widget _buildRow(BuildContext context) {
    final sorted = _sorted();
    return LayoutBuilder(
      builder: (context, constraints) {
        final visible = List.of(sorted);
        final overflow = <BiocentralCommandAction>[];
        while (_rowWidth(context, visible, withMore: overflow.isNotEmpty) > constraints.maxWidth) {
          final candidate = visible.lastWhere((action) => !action.pinned, orElse: () => _moreAction);
          if (identical(candidate, _moreAction)) {
            break; // Only pinned actions left
          }
          visible.remove(candidate);
          overflow.insert(0, candidate);
        }
        overflow.sort((a, b) => sorted.indexOf(a).compareTo(sorted.indexOf(b)));

        final children = <Widget>[];
        String? group;
        for (final action in visible) {
          if (group != null && action.group != group) {
            children.add(const VerticalDivider(width: _dividerWidth));
          } else if (group != null) {
            children.add(const SizedBox(width: BiocentralSpacing.s));
          }
          children.add(_BiocentralCommandActionButton(action: action));
          group = action.group;
        }
        if (overflow.isNotEmpty) {
          children
            ..add(const VerticalDivider(width: _dividerWidth))
            ..add(_buildMoreMenu(overflow));
        }
        return SizedBox(
          height: BiocentralSizes.controlHeight,
          child: Row(children: children),
        );
      },
    );
  }

  Widget _buildMoreMenu(List<BiocentralCommandAction> overflow) {
    return BlocBuilder<BiocentralCommandBloc, BiocentralCommandState>(
      builder: (context, commandState) {
        final menuChildren = <Widget>[];
        String? group;
        for (final action in overflow) {
          if (group != null && action.group != group) {
            menuChildren.add(const Divider(height: 1));
          }
          final bool running = commandState.isBusy() && commandState.origin == action.fullName;
          menuChildren.add(
            MenuItemButton(
              leadingIcon: Icon(action.icon),
              onPressed: running ? null : () => action.open(context),
              child: Text(running ? action.runningLabel : action.label),
            ),
          );
          group = action.group;
        }
        return MenuAnchor(
          menuChildren: menuChildren,
          builder: (context, controller, child) => TextButton.icon(
            onPressed: () => controller.isOpen ? controller.close() : controller.open(),
            icon: const Icon(Icons.more_horiz),
            label: const Text('More'),
          ),
        );
      },
    );
  }
}

/// Toolbar button with the running state of its command (R-06)
class _BiocentralCommandActionButton extends StatelessWidget {
  final BiocentralCommandAction action;

  const _BiocentralCommandActionButton({required this.action});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BiocentralCommandBloc, BiocentralCommandState>(
      builder: (context, commandState) {
        final bool running = commandState.isBusy() && commandState.origin == action.fullName;
        final Widget icon = running
            ? const SizedBox.square(
                dimension: BiocentralSizes.iconSizeSmall,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(action.icon);
        final Widget label = Text(running ? action.runningLabel : action.label);
        final VoidCallback? onPressed = running ? null : () => action.open(context);
        final Widget button = TextButton.icon(onPressed: onPressed, icon: icon, label: label);
        return BiocentralTooltip(message: action.fullName, child: button);
      },
    );
  }
}
