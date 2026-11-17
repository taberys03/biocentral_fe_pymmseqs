import 'package:biocentral/biocentral/bloc/biocentral_sidebar_bloc.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/bloc/biocentral_command_availability.dart';
import 'package:biocentral/sdk/presentation/displays/biocentral_database_update_display.dart';
import 'package:biocentral/sdk/util/widget_util.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class BiocentralCommandGroupScope extends InheritedNotifier<ValueNotifier<Object?>> {
  const BiocentralCommandGroupScope({required super.notifier, required super.child, super.key});

  static ValueNotifier<Object?>? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<BiocentralCommandGroupScope>()?.notifier;
  }
}

class BiocentralCommandWidget extends StatefulWidget {
  final Icon icon;
  final String name;
  final String description;
  final String executeButtonLabel;

  /// Label of the start button while this command runs, e.g. 'Clustering…'
  final String runningButtonLabel;
  final Widget Function() parameterSelection; // Lazy building parameter selection
  final BiocentralCommand? Function()
      collectCommand; // Callback to be executed directly after command widget was pressed
  final Widget Function(BiocentralCommandLog) visualizeResult;

  /// Optional: required inputs that are still missing, in form order, as short sentences ("Select a file first.").
  /// The start button stays disabled while the list is not empty
  final List<String> Function()? missingInputs;

  final BiocentralCommandAvailability commandAvailability;

  final bool alwaysAutoAccept;

  const BiocentralCommandWidget({
    required this.icon,
    required this.name,
    required this.description,
    required this.executeButtonLabel,
    required this.parameterSelection,
    required this.collectCommand,
    required this.visualizeResult,
    required this.commandAvailability,
    this.runningButtonLabel = 'Running…',
    this.alwaysAutoAccept = false,
    this.missingInputs,
    super.key,
  });

  // Default visualization functions
  static Widget visualizeDatabaseResult(BiocentralCommandLog result) {
    final commandResult = result.result?.result;
    if (commandResult == null || commandResult is! BiocentralDatabaseUpdate) {
      // TODO ERROR HANDLING
      return BiocentralStatusIndicator(metaData: result.metaData);
    }
    final databaseUpdate = commandResult;
    return Column(
      children: [
        BiocentralStatusIndicator(metaData: result.metaData),
        BiocentralDatabaseUpdateDisplay(update: databaseUpdate),
      ],
    );
  }

  @override
  State<BiocentralCommandWidget> createState() => _BiocentralCommandWidgetState();
}

class _BiocentralCommandWidgetState extends State<BiocentralCommandWidget> {
  final Object _token = Object();
  bool _selected = false;
  bool _autoAccept = false;

  void _expand() {
    final notifier = BiocentralCommandGroupScope.maybeOf(context);
    if (notifier != null) {
      notifier.value = _token;
    } else {
      setState(() => _selected = true);
    }
  }

  void _collapse() {
    final notifier = BiocentralCommandGroupScope.maybeOf(context);
    if (notifier != null) {
      if (notifier.value == _token) notifier.value = null;
    } else {
      setState(() => _selected = false);
    }
  }

  void executeCommand() {
    final BiocentralCommandBloc commandBloc = context.read<BiocentralCommandBloc>();
    final BiocentralSideBarBloc sideBarBloc = context.read<BiocentralSideBarBloc>();
    final command = widget.collectCommand();
    assert(
      command != null || widget.missingInputs == null || widget.missingInputs!().isNotEmpty,
      '${widget.name}: collectCommand() returned null although missingInputs() is empty',
    );
    if (command != null) {
      final bool autoAccept = widget.alwaysAutoAccept || _autoAccept;
      // With auto-accept, no decision is needed: the Activity button shows a spinner and a snack bar reports the result
      if (autoAccept) {
        _notifyAutoAcceptedResult(commandBloc, sideBarBloc, ScaffoldMessenger.of(context));
      } else {
        sideBarBloc.add(
          BiocentralSideBarChangeVisibilityEvent(displayMode: BiocentralSideBarDisplayMode.activity, force: true),
        );
      }
      commandBloc.add(
        BiocentralCommandExecuteEvent(
          command: command,
          visualizeResult: widget.visualizeResult,
          autoAccept: autoAccept,
          origin: widget.name,
        ),
      );
    }
  }

  /// Waits for the started command to finish and shows a snack bar: a short confirmation on success,
  /// a snack bar that stays until closed on error (errors must not be missed)
  Future<void> _notifyAutoAcceptedResult(
    BiocentralCommandBloc commandBloc,
    BiocentralSideBarBloc sideBarBloc,
    ScaffoldMessengerState messenger,
  ) async {
    final BiocentralCommandState endState;
    try {
      endState = await commandBloc.stream
          .firstWhere(
            (state) =>
                state.origin == widget.name &&
                state.currentCommandLog != null &&
                (state.isFinished() || state.isErrored()),
          );
    } on StateError {
      return; // Bloc closed before the command ended
    }
    final BiocentralCommandLog log = endState.currentCommandLog!;
    final String name = commandDisplayName(log.commandName);
    final bool errored = endState.isErrored();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(errored ? '$name failed: ${log.metaData.error ?? 'unknown error'}' : '$name done, result saved'),
          persist: errored,
          showCloseIcon: errored,
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'Open activity',
            onPressed: () => sideBarBloc.add(
              BiocentralSideBarChangeVisibilityEvent(displayMode: BiocentralSideBarDisplayMode.activity, force: true),
            ),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final notifier = BiocentralCommandGroupScope.maybeOf(context);
    final isExpanded = notifier != null ? notifier.value == _token : _selected;

    final unselectedWidget = InkWell(
      onTap: widget.commandAvailability.available ? _expand : null,
      child: Card(
        color: widget.commandAvailability.available ? null : Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Row(
            children: [
              IconButton.filled(
                onPressed: widget.commandAvailability.available ? _expand : null,
                icon: widget.icon,
              ),
              const SizedBox(width: 8),
              Text(
                widget.name,
                style: TextStyle(
                  color: widget.commandAvailability.available ? null : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!isExpanded) {
      if (!widget.commandAvailability.available) {
        return BiocentralTooltip(
          message: widget.commandAvailability.unavailableMessage ?? 'Command currently not available',
          child: unselectedWidget,
        );
      }
      return BiocentralTooltip(message: widget.description, child: unselectedWidget);
    }

    return ExpansionTile(
      title: Text(widget.name),
      leading: widget.icon,
      initiallyExpanded: true,
      showTrailingIcon: false,
      onExpansionChanged: (v) => _collapse(),
      children: [
        Text(widget.description),
        const Divider(),
        const Text('Select Parameters:'),
        widget.parameterSelection(),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Checkbox(
              value: widget.alwaysAutoAccept || _autoAccept,
              onChanged: widget.alwaysAutoAccept
                  ? null
                  : (bool? value) {
                      setState(() {
                        _autoAccept = value ?? false;
                      });
                    },
            ),
            const Text('Automatically accept result'),
            const SizedBox(width: 16),
            // Running state comes from the command bloc, so it survives switching tabs and collapsing the form
            // Flexible so the missing-input hint wraps instead of overflowing
            Flexible(
              child: BlocBuilder<BiocentralCommandBloc, BiocentralCommandState>(
                builder: (context, commandState) {
                  final bool running = commandState.isBusy() && commandState.origin == widget.name;
                  final List<String> missing = widget.missingInputs?.call() ?? const [];
                  final Widget button = FilledButton.icon(
                    onPressed: running || missing.isNotEmpty ? null : executeCommand,
                    icon: running
                        ? const SizedBox.square(
                            dimension: BiocentralSizes.iconSizeSmall,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.play_circle_outline),
                    label: Text(running ? widget.runningButtonLabel : widget.executeButtonLabel),
                  );
                  if (running || missing.isEmpty) {
                    return button;
                  }
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      BiocentralTooltip(message: missing.join('\n'), child: button),
                      const SizedBox(width: BiocentralSpacing.s),
                      Flexible(child: Text(missing.first, style: BiocentralTypography.helper(context))),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ].withPadding(const Padding(padding: EdgeInsets.all(4.0))),
    );
  }
}
