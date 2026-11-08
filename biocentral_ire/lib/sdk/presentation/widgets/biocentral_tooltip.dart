import 'package:flutter/material.dart';

import 'package:biocentral/sdk/presentation/style/biocentral_spacing.dart';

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
