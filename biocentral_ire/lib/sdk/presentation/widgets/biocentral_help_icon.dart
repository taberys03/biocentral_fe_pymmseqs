import 'package:biocentral/sdk/presentation/style/biocentral_spacing.dart';
import 'package:biocentral/sdk/util/help_texts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// "?" icon with an explanatory tooltip, same icon as next to the training config fields.
/// The analogy (if any) is shown in italics below the text.
///
/// Hover shows the tooltip as usual. A tap/click opens it until the user taps elsewhere or presses Esc.
/// [TooltipTriggerMode.tap] would close it again after its show duration (or when the mouse leaves),
/// so the tap opens it with [TooltipState.ensureTooltipVisible] instead, which has no timer
class BiocentralHelpIcon extends StatefulWidget {
  final HelpText help;

  const BiocentralHelpIcon(this.help, {super.key});

  @override
  State<BiocentralHelpIcon> createState() => _BiocentralHelpIconState();
}

class _BiocentralHelpIconState extends State<BiocentralHelpIcon> {
  static const double _maxTooltipWidth = 360;

  final GlobalKey<TooltipState> _tooltipKey = GlobalKey<TooltipState>();
  final FocusNode _focusNode = FocusNode(debugLabel: 'BiocentralHelpIcon');

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _open() {
    // Focus, so that Esc reaches this icon before the dialog (which would close on Esc)
    _focusNode.requestFocus();
    _tooltipKey.currentState?.ensureTooltipVisible();
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape && Tooltip.dismissAllToolTips()) {
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final HelpText help = widget.help;
    return Focus(
      focusNode: _focusNode,
      onKeyEvent: _handleKey,
      child: Tooltip(
        key: _tooltipKey,
        richMessage: TextSpan(
          text: help.text,
          children: [
            if (help.analogy != null)
              TextSpan(text: '\n${help.analogy}', style: const TextStyle(fontStyle: FontStyle.italic)),
          ],
        ),
        triggerMode: TooltipTriggerMode.manual,
        constraints: const BoxConstraints(maxWidth: _maxTooltipWidth),
        margin: const EdgeInsets.all(BiocentralSpacing.l),
        padding: const EdgeInsets.all(BiocentralSpacing.s),
        child: IconButton(
          icon: const Icon(Icons.help_outline),
          color: Theme.of(context).colorScheme.primary,
          iconSize: BiocentralSizes.iconSizeSmall,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(
            minWidth: BiocentralSizes.minTapTarget,
            minHeight: BiocentralSizes.minTapTarget,
          ),
          onPressed: _open,
        ),
      ),
    );
  }
}
