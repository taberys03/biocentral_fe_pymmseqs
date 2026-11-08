import 'package:biocentral/sdk/presentation/style/biocentral_spacing.dart';
import 'package:biocentral/sdk/util/widget_util.dart';
import 'package:flutter/material.dart';

/// small: max 480 px wide, medium: max 720 px wide,
/// large: 80 % of the window width (for wiki/tutorial content).
enum BiocentralDialogSize { small, medium, large }

class BiocentralDialog extends StatefulWidget {
  final BiocentralDialogSize size;
  final List<Widget> children;

  const BiocentralDialog({required this.children, super.key, this.size = BiocentralDialogSize.medium});

  @override
  State<BiocentralDialog> createState() => _BiocentralDialogState();
}

class _BiocentralDialogState extends State<BiocentralDialog> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeInAnimation;

  @override
  void initState() {
    super.initState();

    // Set up the fade animation controller and animation
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
    _fadeInAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(_controller);

    // Start the animation to fade in the dialog
    _controller.forward();
  }

  @override
  Widget build(BuildContext context) {
    final Size windowSize = MediaQuery.sizeOf(context);
    final double maxWidth = switch (widget.size) {
      BiocentralDialogSize.small => 480,
      BiocentralDialogSize.medium => 720,
      BiocentralDialogSize.large => windowSize.width * 0.8,
    };
    // Large dialogs keep their width, small and medium ones fit their content
    final double minWidth = widget.size == BiocentralDialogSize.large ? maxWidth : 0;

    return AnimatedBuilder(
      animation: _fadeInAnimation,
      builder: (context, child) {
        return Opacity(
          opacity: _fadeInAnimation.value,
          child: Dialog(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: minWidth,
                maxWidth: maxWidth,
                maxHeight: windowSize.height * 0.85,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: BiocentralSpacing.xl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  mainAxisSize: MainAxisSize.min,
                  children: widget.children.withPadding(
                    const Padding(
                      padding: EdgeInsets.all(BiocentralSpacing.l),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

mixin BiocentralDialogCloseMixin<T extends StatefulWidget> on State<T> {
  /// Close the current dialog and optionally execute fallback directly after closing
  void closeDialog({dynamic Function()? callback}) {
    Navigator.of(context).pop();
    callback?.call();
  }
}
