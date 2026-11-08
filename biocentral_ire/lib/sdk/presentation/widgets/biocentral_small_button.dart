import 'package:flutter/material.dart';

import 'package:biocentral/sdk/presentation/style/biocentral_spacing.dart';

class BiocentralSmallButton extends StatefulWidget {
  final void Function()? onTap;
  final String label;

  /// true: main action (FilledButton), false: secondary action (OutlinedButton)
  final bool primary;

  const BiocentralSmallButton({required this.onTap, required this.label, super.key, this.primary = true});

  @override
  State<BiocentralSmallButton> createState() => _BiocentralSmallButtonState();
}

class _BiocentralSmallButtonState extends State<BiocentralSmallButton> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: BiocentralSizes.controlHeight,
      child: widget.primary
          ? FilledButton(onPressed: widget.onTap, child: Text(widget.label))
          : OutlinedButton(onPressed: widget.onTap, child: Text(widget.label)),
    );
  }
}
