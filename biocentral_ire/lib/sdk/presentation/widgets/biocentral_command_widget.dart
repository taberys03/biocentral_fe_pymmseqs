import 'package:biocentral/biocentral/bloc/biocentral_sidebar_bloc.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/bloc/biocentral_command_availability.dart';
import 'package:biocentral/sdk/presentation/displays/biocentral_database_update_display.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Step offered in the snack bar once the result of a command was saved, e.g. "Clustering done" · "Split data"
class BiocentralCommandNextStep {
  final String doneMessage;
  final String actionLabel;

  /// Id of the [BiocentralCommandAction] that the snack bar action opens
  final String actionId;

  /// Optional: opens the next step instead of the action's default form, e.g. the split dialog at step 2
  /// with the column the command created
  final void Function(BuildContext launchContext, BiocentralCommand command)? open;

  const BiocentralCommandNextStep({
    required this.doneMessage,
    required this.actionLabel,
    required this.actionId,
    this.open,
  });
}

/// Second start button left of the primary one, e.g. "Cluster & split data": the command runs inside the dialog
/// with its progress, the result is saved without an accept step, then the dialog closes and [onSaved] continues
class BiocentralCommandInDialogStart {
  final String label;

  /// Label while the command runs, e.g. 'Clustering…'
  final String runningLabel;

  /// Called with the context the dialog was opened from and the command that ran, e.g. to open the next dialog.
  /// If the dialog was closed while the command ran, the next step snack bar is offered instead.
  /// With [closesDialog] false, it is called with the dialog's context and the dialog stays open
  final void Function(BuildContext context, BiocentralCommand command) onSaved;

  /// Optional: runs this command instead of the form's own, e.g. a clustering inside the split dialog
  final BiocentralCommand? Function()? collectCommand;

  final bool closesDialog;

  const BiocentralCommandInDialogStart({
    required this.label,
    required this.runningLabel,
    required this.onSaved,
    this.collectCommand,
    this.closesDialog = true,
  });
}

/// Forms in several steps: a step indicator in the title, Back and Next in the footer.
/// The command starts on the last step
class BiocentralCommandSteps {
  /// Short step names, e.g. ['Group', 'Split & check']
  final List<String> labels;

  /// Index of the shown step
  final int current;
  final VoidCallback onBack;
  final VoidCallback onNext;

  /// Inputs that are still missing before Next can be pressed, see [BiocentralCommandWidget.missingInputs]
  final List<String> Function()? missingInputs;

  const BiocentralCommandSteps({
    required this.labels,
    required this.current,
    required this.onBack,
    required this.onNext,
    this.missingInputs,
  });

  bool get isFirst => current == 0;

  bool get isLast => current == labels.length - 1;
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

  /// Size of the dialog the form opens in
  final BiocentralDialogSize dialogSize;

  /// Optional: offered in a snack bar once the result was saved (automatically or via Accept in Activity)
  final BiocentralCommandNextStep? nextStep;

  /// Optional: second start button that runs the command inside the dialog.
  /// On a step before the last one (see [steps]) it replaces Next as the primary button
  final BiocentralCommandInDialogStart? inDialogStart;

  /// Optional: the form has several steps
  final BiocentralCommandSteps? steps;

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
    this.dialogSize = BiocentralDialogSize.medium,
    this.nextStep,
    this.inDialogStart,
    this.steps,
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
  bool _autoAccept = false;

  // The command was started with [BiocentralCommandWidget.inDialogStart] and shows its progress in this dialog
  bool _runningInDialog = false;

  String get _autoAcceptKey => 'autoAccept.${widget.name}';

  @override
  void initState() {
    super.initState();
    _loadAutoAccept();
  }

  /// "Automatically accept result" is remembered per command
  Future<void> _loadAutoAccept() async {
    final prefs = await SharedPreferences.getInstance();
    final bool? stored = prefs.getBool(_autoAcceptKey);
    if (stored != null && mounted) {
      setState(() => _autoAccept = stored);
    }
  }

  Future<void> _setAutoAccept(bool value) async {
    setState(() => _autoAccept = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoAcceptKey, value);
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
      final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
      // The dialog closes on start, so the next step opens from the context the dialog was opened from
      final BuildContext? launchContext = BiocentralCommandLaunchContext.maybeOf(context);
      final ModalRoute<dynamic>? dialogRoute = ModalRoute.of(context);
      // Close first: the command and the Activity panel start once the dialog has faded out, so their work
      // doesn't block the closing animation. The command runs in the background; its toolbar button shows the
      // running state
      Navigator.of(context).pop();
      runAfterRouteClosed(dialogRoute, () {
        // With auto-accept, no decision is needed: the Activity button shows a spinner and a snack bar reports
        // the result
        if (autoAccept) {
          _notifyAutoAcceptedResult(commandBloc, sideBarBloc, messenger);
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
            onAccepted: widget.nextStep == null ? null : () => _showNextStep(messenger, launchContext, command),
          ),
        );
      });
    }
  }

  /// Runs the command inside the dialog and saves its result automatically, see [BiocentralCommandInDialogStart]
  void _executeInDialog() {
    final BiocentralCommandInDialogStart inDialogStart = widget.inDialogStart!;
    final BiocentralCommandBloc commandBloc = context.read<BiocentralCommandBloc>();
    final BiocentralSideBarBloc sideBarBloc = context.read<BiocentralSideBarBloc>();
    final command = (inDialogStart.collectCommand ?? widget.collectCommand)();
    if (command == null) {
      return;
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final NavigatorState navigator = Navigator.of(context);
    final BuildContext? launchContext = BiocentralCommandLaunchContext.maybeOf(context);
    setState(() => _runningInDialog = true);
    _notifyAutoAcceptedResult(commandBloc, sideBarBloc, messenger, inDialog: true);
    commandBloc.add(
      BiocentralCommandExecuteEvent(
        command: command,
        visualizeResult: widget.visualizeResult,
        autoAccept: true,
        origin: widget.name,
        onAccepted: () {
          if (!inDialogStart.closesDialog) {
            if (mounted) {
              setState(() => _runningInDialog = false);
              inDialogStart.onSaved(context, command);
            }
          } else if (mounted && launchContext != null && launchContext.mounted) {
            // The result was just saved on this frame; open the next dialog once this one has faded out
            final ModalRoute<dynamic>? dialogRoute = ModalRoute.of(context);
            navigator.pop();
            runAfterRouteClosed(dialogRoute, () {
              if (launchContext.mounted) inDialogStart.onSaved(launchContext, command);
            });
          } else if (widget.nextStep != null) {
            _showNextStep(messenger, launchContext, command);
          }
        },
      ),
    );
  }

  /// "Clustering done" · "Split data": replaces the generic confirmation once the result was saved
  void _showNextStep(ScaffoldMessengerState messenger, BuildContext? launchContext, BiocentralCommand command) {
    final BiocentralCommandNextStep nextStep = widget.nextStep!;
    final bool canOpen = launchContext != null &&
        launchContext.mounted &&
        BiocentralCommandActions.byId(launchContext, nextStep.actionId) != null;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(nextStep.doneMessage),
          persist: false,
          duration: const Duration(seconds: 8),
          action: canOpen
              ? SnackBarAction(
                  label: nextStep.actionLabel,
                  onPressed: () {
                    if (!launchContext.mounted) {
                      return;
                    }
                    if (nextStep.open != null) {
                      nextStep.open!(launchContext, command);
                    } else {
                      BiocentralCommandActions.byId(launchContext, nextStep.actionId)?.open(launchContext);
                    }
                  },
                )
              : null,
        ),
      );
  }

  /// Waits for the started command to finish and shows a snack bar: a short confirmation on success,
  /// a snack bar that stays until closed on error (errors must not be missed)
  Future<void> _notifyAutoAcceptedResult(
    BiocentralCommandBloc commandBloc,
    BiocentralSideBarBloc sideBarBloc,
    ScaffoldMessengerState messenger, {
    bool inDialog = false,
  }) async {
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
    if (!errored && (widget.nextStep != null || inDialog)) {
      return; // The next step (dialog or snack bar) confirms the saved result instead, see _executeInDialog
    }
    if (errored && inDialog && mounted) {
      return; // The open dialog shows the error itself
    }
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
  Widget build(BuildContext context) => _buildDialog(context);

  /// "1. Group   2. Split & check" with the shown step highlighted
  Widget _buildStepIndicator(BuildContext context, BiocentralCommandSteps steps) {
    final TextStyle? style = Theme.of(context).textTheme.labelLarge;
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Wrap(
      spacing: BiocentralSpacing.xl,
      runSpacing: BiocentralSpacing.xs,
      children: [
        for (int i = 0; i < steps.labels.length; i++)
          Text(
            '${i + 1}. ${steps.labels[i]}',
            style: i == steps.current
                ? style?.copyWith(color: colors.primary, fontWeight: FontWeight.w600)
                : style?.copyWith(color: colors.onSurfaceVariant),
          ),
      ],
    );
  }

  /// Dialog with the full command name as title, the form, and a footer:
  /// auto-accept checkbox · Cancel · start button, with the reason above when it can't start yet.
  /// Forms with [BiocentralCommandWidget.steps] show Back · Cancel · Next until the last step
  Widget _buildDialog(BuildContext context) {
    final BiocentralCommandSteps? steps = widget.steps;
    final bool beforeLastStep = steps != null && !steps.isLast;
    return BiocentralDialog(
      size: widget.dialogSize,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.name),
          const SizedBox(height: BiocentralSpacing.xs),
          Text(widget.description, style: BiocentralTypography.helper(context)),
          if (steps != null) ...[
            const SizedBox(height: BiocentralSpacing.s),
            _buildStepIndicator(context, steps),
          ],
        ],
      ),
      footer: BlocBuilder<BiocentralCommandBloc, BiocentralCommandState>(
        builder: (context, commandState) {
          final bool running = commandState.isBusy() && commandState.origin == widget.name;
          final List<String> missing = [
            if (!widget.commandAvailability.available)
              widget.commandAvailability.unavailableMessage ?? 'Command currently not available',
            ...?(beforeLastStep ? steps.missingInputs : widget.missingInputs)?.call(),
          ];
          final bool canStart = !running && missing.isEmpty;
          final bool ownState = _runningInDialog && commandState.origin == widget.name;
          final bool runningInDialog = running && ownState;
          final bool erroredInDialog = ownState && commandState.isErrored();
          const Widget spinner = SizedBox.square(
            dimension: BiocentralSizes.iconSizeSmall,
            child: CircularProgressIndicator(strokeWidth: 2),
          );
          final BiocentralCommandInDialogStart? inDialogStart = widget.inDialogStart;
          final Widget inDialogStartIcon = runningInDialog ? spinner : const Icon(Icons.fast_forward_outlined);
          final Widget? inDialogStartLabel = inDialogStart == null
              ? null
              : Text(runningInDialog ? inDialogStart.runningLabel : inDialogStart.label);

          Widget primaryButton;
          Widget? secondaryButton;
          if (beforeLastStep) {
            // Before the last step, the in-dialog start (e.g. "Cluster & continue") replaces Next
            primaryButton = inDialogStart != null
                ? FilledButton.icon(
                    onPressed: canStart ? _executeInDialog : null,
                    icon: inDialogStartIcon,
                    label: inDialogStartLabel!,
                  )
                : FilledButton.icon(
                    onPressed: canStart ? steps.onNext : null,
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text('Next'),
                  );
          } else {
            primaryButton = FilledButton.icon(
              onPressed: canStart ? executeCommand : null,
              icon: running && !runningInDialog ? spinner : const Icon(Icons.play_circle_outline),
              label: Text(running && !runningInDialog ? widget.runningButtonLabel : widget.executeButtonLabel),
            );
            if (inDialogStart != null) {
              secondaryButton = OutlinedButton.icon(
                onPressed: canStart ? _executeInDialog : null,
                icon: inDialogStartIcon,
                label: inDialogStartLabel!,
              );
            }
          }
          if (!running && missing.isNotEmpty) {
            primaryButton = BiocentralTooltip(message: missing.join('\n'), child: primaryButton);
            if (secondaryButton != null) {
              secondaryButton = BiocentralTooltip(message: missing.join('\n'), child: secondaryButton);
            }
          }
          final BiocentralCommandProgress? progress = commandState.currentCommandLog?.metaData.latestProgress();
          final int? progressTotal = progress?.total;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (runningInDialog)
                Padding(
                  padding: const EdgeInsets.only(bottom: BiocentralSpacing.s),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      LinearProgressIndicator(
                        value: progressTotal != null && progressTotal > 0 ? progress!.current / progressTotal : null,
                      ),
                      const SizedBox(height: BiocentralSpacing.xs),
                      Text(progress?.information ?? '', style: BiocentralTypography.helper(context)),
                    ],
                  ),
                ),
              if (erroredInDialog)
                Padding(
                  padding: const EdgeInsets.only(bottom: BiocentralSpacing.s),
                  child: Text(
                    '${commandDisplayName(commandState.currentCommandLog!.commandName)} failed: '
                    '${commandState.currentCommandLog!.metaData.error ?? 'unknown error'}',
                    style: BiocentralTypography.helper(context).copyWith(color: Theme.of(context).colorScheme.error),
                    textAlign: TextAlign.end,
                  ),
                ),
              if (!running && missing.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: BiocentralSpacing.s),
                  child: Text(missing.first, style: BiocentralTypography.helper(context), textAlign: TextAlign.end),
                ),
              Row(
                children: [
                  // The result is decided on the last step, so the checkbox only shows there
                  if (beforeLastStep)
                    const Spacer()
                  else ...[
                    Checkbox(
                      value: widget.alwaysAutoAccept || _autoAccept,
                      onChanged: widget.alwaysAutoAccept ? null : (bool? value) => _setAutoAccept(value ?? false),
                    ),
                    // Takes all free width, so the buttons end at the right edge (with a Spacer next to a
                    // Flexible, both get half of the free width and the buttons end up too far left)
                    const Expanded(child: Text('Automatically accept result')),
                  ],
                  if (steps != null && !steps.isFirst) ...[
                    TextButton.icon(
                      onPressed: runningInDialog ? null : steps.onBack,
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Back'),
                    ),
                    const SizedBox(width: BiocentralSpacing.s),
                  ],
                  TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
                  const SizedBox(width: BiocentralSpacing.s),
                  if (secondaryButton != null) ...[
                    secondaryButton,
                    const SizedBox(width: BiocentralSpacing.s),
                  ],
                  primaryButton,
                ],
              ),
            ],
          );
        },
      ),
      children: [widget.parameterSelection()],
    );
  }
}
