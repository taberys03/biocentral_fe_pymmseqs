import 'package:flutter/material.dart';

import 'package:biocentral/sdk/presentation/style/biocentral_spacing.dart';

/// Tooltip for a [Tab]: [TabBar] reads the height of its tabs from [PreferredSizeWidget], so a plain wrapper
/// would shrink the tab row (a tab with text and icon is 72 px, the default 46 px) and change its padding
@immutable
class BiocentralTabTooltip extends StatelessWidget implements PreferredSizeWidget {
  final String message;
  final PreferredSizeWidget tab;

  const BiocentralTabTooltip({required this.message, required this.tab, super.key});

  @override
  Size get preferredSize => tab.preferredSize;

  @override
  Widget build(BuildContext context) => BiocentralTooltip(message: message, child: tab);
}

class BiocentralTooltip extends StatefulWidget {
  final String message;
  final Widget child;
  final Color? color;

  const BiocentralTooltip({required this.message, required this.child, super.key, this.color});

  @override
  State<BiocentralTooltip> createState() => _BiocentralTooltipState();
}

class _BiocentralTooltipState extends State<BiocentralTooltip> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.message,
      decoration: widget.color == null
          ? null
          : BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(BiocentralRadius.s)),
      child: widget.child,
    );
  }
}
