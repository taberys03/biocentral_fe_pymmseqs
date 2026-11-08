import 'package:flutter/material.dart';

import 'package:biocentral/sdk/presentation/style/biocentral_spacing.dart';

class BiocentralButton extends StatefulWidget {
  final void Function()? onTap;
  final IconData iconData;
  final String? label;

  const BiocentralButton({
    required this.onTap,
    required this.iconData,
    super.key,
    this.label,
  });

  @override
  State<BiocentralButton> createState() => _BiocentralButtonState();
}

class _BiocentralButtonState extends State<BiocentralButton> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return buildButton(widget.onTap);
  }

  Widget buildButton(void Function()? onTap) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: BiocentralSpacing.s, vertical: BiocentralSpacing.xs),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: BiocentralSizes.minTapTarget,
          maxWidth: BiocentralSizes.minTapTarget,
          minHeight: BiocentralSizes.minTapTarget,
          maxHeight: BiocentralSizes.minTapTarget,
        ),
        child: Material(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BiocentralRadius.m),
            side: BorderSide(
              color: onTap == null ? colors.outlineVariant : Colors.transparent,
            ),
          ),
          color: onTap == null ? colors.onSurface.withValues(alpha: 0.1) : colors.primary.withValues(alpha: 0.9),
          child: InkWell(
            borderRadius: BorderRadius.circular(BiocentralRadius.m),
            splashColor: colors.onPrimary.withValues(alpha: 0.1),
            highlightColor: colors.onPrimary.withValues(alpha: 0.1),
            onTap: onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  widget.iconData,
                  size: BiocentralSizes.iconSize,
                  color: onTap == null ? colors.error : colors.onPrimary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
