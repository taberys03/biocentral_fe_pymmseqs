import 'package:flutter/material.dart';

import 'package:biocentral/sdk/presentation/style/biocentral_spacing.dart';

/// Tab row of the app bar. [trailing] sits at its right end, outside the scrollable tabs and visually
/// separated from them (e.g. the Activity button, W4): it is a button, not a tab, and never gets an indicator
class BiocentralCommandTabBar extends TabBar {
  final Widget? trailing;

  const BiocentralCommandTabBar({
    required super.tabs,
    required TabController super.controller,
    this.trailing,
    super.key,
  });

  @override
  State<BiocentralCommandTabBar> createState() => _BiocentralCommandTabBarState();
}

class _BiocentralCommandTabBarState extends State<BiocentralCommandTabBar> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final Widget tabBar = TabBar(
      controller: widget.controller,
      isScrollable: true,
      labelColor: Theme.of(context).colorScheme.onSurface,
      unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant,
      indicatorSize: TabBarIndicatorSize.tab,
      indicator: UnderlineTabIndicator(
        borderSide: BorderSide(
          width: 4.0,
          color: Theme.of(context).colorScheme.primary,
        ),
        insets: const EdgeInsets.symmetric(horizontal: 16.0),
      ),
      tabs: widget.tabs,
    );
    return Row(
      children: [
        Flexible(child: Align(alignment: Alignment.centerLeft, child: tabBar)),
        if (widget.trailing != null) ...[
          const SizedBox(width: BiocentralSpacing.m),
          const SizedBox(
            height: BiocentralSizes.iconSize,
            child: VerticalDivider(width: BiocentralSpacing.m),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: BiocentralSpacing.s),
            child: widget.trailing,
          ),
        ],
      ],
    );
  }
}
