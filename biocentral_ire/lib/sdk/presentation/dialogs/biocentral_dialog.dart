import 'dart:async';

import 'package:biocentral/sdk/presentation/style/biocentral_spacing.dart';
import 'package:biocentral/sdk/util/widget_util.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/single_child_widget.dart';

/// small: max 480 px wide, medium: max 720 px wide,
/// large: 80 % of the window width (for wiki/tutorial content).
enum BiocentralDialogSize { small, medium, large }

/// Uses the standard [showDialog] transition (short fade in and out), without an own animation
class BiocentralDialog extends StatelessWidget {
  final BiocentralDialogSize size;
  final List<Widget> children;

  /// Optional header and footer. They stay in place while the children scroll
  final Widget? title;
  final Widget? footer;

  const BiocentralDialog({
    required this.children,
    super.key,
    this.size = BiocentralDialogSize.medium,
    this.title,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final Size windowSize = MediaQuery.sizeOf(context);
    final double maxWidth = switch (size) {
      BiocentralDialogSize.small => 480,
      BiocentralDialogSize.medium => 720,
      BiocentralDialogSize.large => windowSize.width * 0.8,
    };
    // Large dialogs keep their width, small and medium ones fit their content
    final double minWidth = size == BiocentralDialogSize.large ? maxWidth : 0;

    Widget content = SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: BiocentralSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        mainAxisSize: MainAxisSize.min,
        children: children.withPadding(
          const Padding(
            padding: EdgeInsets.all(BiocentralSpacing.l),
          ),
        ),
      ),
    );
    if (title != null || footer != null) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                BiocentralSpacing.xl,
                BiocentralSpacing.xl,
                BiocentralSpacing.xl,
                BiocentralSpacing.s,
              ),
              child: DefaultTextStyle.merge(
                style: Theme.of(context).textTheme.titleLarge,
                child: title!,
              ),
            ),
          Flexible(child: content),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                BiocentralSpacing.xl,
                BiocentralSpacing.s,
                BiocentralSpacing.xl,
                BiocentralSpacing.xl,
              ),
              child: footer,
            ),
        ],
      );
    }

    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: minWidth,
          maxWidth: maxWidth,
          maxHeight: windowSize.height * 0.85,
        ),
        child: content,
      ),
    );
  }
}

mixin BiocentralDialogCloseMixin<T extends StatefulWidget> on State<T> {
  /// Close the current dialog and optionally execute fallback directly after closing
  void closeDialog({dynamic Function()? callback}) {
    Navigator.of(context).pop();
    callback?.call();
  }
}

/// Runs [action] once the exit transition of the (just popped) [route] has finished.
/// Heavy work started on the closing frame (running a command, database updates, the next dialog) blocks the
/// fade-out, so the dialog lingers or leaves a ghost frame. Falls back to the next frame without an animation,
/// and to a timer in case the transition never reports that it ended
void runAfterRouteClosed(ModalRoute<dynamic>? route, VoidCallback action) {
  bool done = false;
  void runOnce() {
    if (done) return;
    done = true;
    action();
  }

  final Animation<double>? animation = route?.animation;
  if (animation == null || animation.status == AnimationStatus.dismissed) {
    WidgetsBinding.instance.addPostFrameCallback((_) => runOnce());
    WidgetsBinding.instance.scheduleFrame();
    return;
  }
  void listener(AnimationStatus status) {
    if (status == AnimationStatus.dismissed) {
      animation.removeStatusListener(listener);
      runOnce();
    }
  }

  animation.addStatusListener(listener);
  Timer(const Duration(seconds: 1), runOnce);
}

/// The plugin blocs of the project view. Dialogs are separate routes and don't see them otherwise,
/// so [showBiocentralDialog] provides them again
class BiocentralDialogProviders extends InheritedWidget {
  final List<SingleChildWidget> providers;

  const BiocentralDialogProviders({required this.providers, required super.child, super.key});

  static List<SingleChildWidget> of(BuildContext context) {
    return context.getInheritedWidgetOfExactType<BiocentralDialogProviders>()?.providers ?? const [];
  }

  @override
  bool updateShouldNotify(BiocentralDialogProviders oldWidget) => providers != oldWidget.providers;
}

/// [showDialog] with the plugin blocs of the project view available inside the dialog
Future<T?> showBiocentralDialog<T>({required BuildContext context, required WidgetBuilder builder}) {
  final List<SingleChildWidget> providers = BiocentralDialogProviders.of(context);
  return showDialog<T>(
    context: context,
    builder: (dialogContext) => providers.isEmpty
        ? builder(dialogContext)
        : MultiBlocProvider(providers: providers, child: Builder(builder: builder)),
  );
}
