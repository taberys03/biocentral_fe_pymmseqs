import 'package:biocentral/biocentral/bloc/biocentral_command_log_bloc.dart';
import 'package:biocentral/biocentral/bloc/biocentral_sidebar_bloc.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class BiocentralCommandLogView extends StatefulWidget {
  const BiocentralCommandLogView({super.key});

  @override
  State<BiocentralCommandLogView> createState() => _BiocentralCommandLogViewState();
}

class _BiocentralCommandLogViewState extends State<BiocentralCommandLogView> {
  final logScrollController = ScrollController();

  bool _hasOperatingLog = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // An empty panel has no scroll view, so the controller is not attached yet (B5)
      if (logScrollController.hasClients) {
        logScrollController.jumpTo(logScrollController.position.maxScrollExtent);
      }
    });
  }

  void onNewLogAdded() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (logScrollController.hasClients) {
        Future.delayed(const Duration(milliseconds: 75), () {
          if (logScrollController.hasClients) {
            logScrollController.animateTo(
              logScrollController.position.maxScrollExtent,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
          }
        });
      }
    });
  }

  /// Close the activity panel after accept/discard and confirm the decision with a snackbar
  void onResultDecision(BiocentralCommandLog log, {required bool accepted}) {
    final sideBarBloc = context.read<BiocentralSideBarBloc>();
    sideBarBloc.add(BiocentralSideBarChangeVisibilityEvent(displayMode: BiocentralSideBarDisplayMode.none, force: true));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${commandDisplayName(log.commandName)} ${accepted ? 'accepted' : 'discarded'}'),
          // Snack bars with an action persist by default; this confirmation should disappear on its own
          persist: false,
          duration: Constants.snackBarDuration,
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
    return BlocBuilder<BiocentralCommandBloc, BiocentralCommandState>(
      builder: (context, commandState) {
        final newOperatingLog = commandState.currentCommandLog != null;
        if (!_hasOperatingLog && newOperatingLog) {
          onNewLogAdded();
        }
        _hasOperatingLog = newOperatingLog;
        return BlocBuilder<BiocentralCommandLogBloc, BiocentralCommandLogState>(
          builder: (context, logState) {
            final length = logState.commandLogs.length + (_hasOperatingLog ? 1 : 0);
            if (length == 0) {
              return BiocentralLogContainer(
                title: 'Activity',
                logsWidget: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(BiocentralSpacing.l),
                    child: Text(
                      'No actions run yet. Results you can accept or discard will appear here.',
                      textAlign: TextAlign.center,
                      style: BiocentralTypography.helper(context),
                    ),
                  ),
                ),
              );
            }
            return BiocentralLogContainer(
              title: 'Activity',
              logsWidget: SingleChildScrollView(
                controller: logScrollController,
                child: Column(
                  children: List.generate(length, (index) {
                    final buildArrow = index < length - 1;
                    if (index < logState.commandLogs.length) {
                      final BiocentralCommandLog log = logState.commandLogs[index];
                      return Column(
                        children: [
                          buildCommandLogDisplay(log),
                          if (buildArrow) const Icon(Icons.arrow_downward_rounded),
                        ],
                      );
                    } else {
                      return buildOperatingCommandLogDisplay(context.read<BiocentralCommandBloc>(), commandState);
                    }
                  }),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget buildCommandLogDisplay(BiocentralCommandLog log) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: BiocentralSpacing.xxs),
      child: Card(
        child: ExpansionTile(
          leading: getIconByCommandType(log),
          title: Text(commandDisplayName(log.commandName), style: Theme.of(context).textTheme.titleSmall),
          children: [
            buildCommandConfigTile(log.commandConfig),
            buildMetaDataTile(log.metaData),
            buildResultTile(log.result),
          ],
        ),
      ),
    );
  }

  Widget buildOperatingCommandLogDisplay(BiocentralCommandBloc commandBloc, BiocentralCommandState commandState) {
    if (commandState.currentCommandLog == null) {
      return Container();
    }
    if (commandState.visualizeResult == null) {
      print('Warning: Missing visualize function!');
      return Container();
    }
    final log = commandState.currentCommandLog!;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: BiocentralSpacing.xxs),
      child: FadeScaleOnce(
        key: ValueKey(log.toString().hashCode), // Unique key ensures animation plays for each new log
        child: Card(
          child: ExpansionTile(
            leading: buildOperatingIcon(log),
            initiallyExpanded: true,
            title: Text(commandDisplayName(log.commandName), style: Theme.of(context).textTheme.titleSmall),
            children: [
              buildCommandConfigTile(log.commandConfig),
              buildMetaDataTile(log.metaData),
              buildResultVisualization(commandState),
              buildResultDecision(commandBloc, log),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildOperatingIcon(BiocentralCommandLog log) {
    if (log.commandStatus == BiocentralCommandStatus.operating) {
      return const CircularProgressIndicator();
    }
    // Only a finished command gets the success check; an errored one shows the error state
    final bool errored = log.commandStatus == BiocentralCommandStatus.errored || log.metaData.error != null;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Stack(
      alignment: Alignment.center,
      children: [
        CircularProgressIndicator(value: 1.0, color: errored ? colorScheme.error : null),
        Container(
          width: BiocentralSizes.iconSize,
          height: BiocentralSizes.iconSize,
          decoration: BoxDecoration(
            color: errored ? colorScheme.error : context.bioColors.success,
            shape: BoxShape.circle,
          ),
          child: Icon(
            errored ? Icons.close : Icons.check,
            color: errored ? colorScheme.onError : context.bioColors.onSuccess,
            size: 14,
          ),
        ),
      ],
    );
  }

  Widget getIconByCommandType(BiocentralCommandLog log) {
    if (log.commandStatus == BiocentralCommandStatus.operating) {
      return const CircularProgressIndicator();
    }
    final commandName = log.commandName.toLowerCase();
    if (commandName.contains('load') || commandName.contains('file')) {
      return const Icon(Icons.file_open);
    }
    if (commandName.contains('train')) {
      return const Icon(Icons.model_training);
    }
    if (commandName.contains('calculate')) {
      return const Icon(Icons.calculate_outlined);
    }
    if (commandName.contains('retrieve')) {
      return const Icon(Icons.nature_people_rounded);
    }
    if (commandName.contains('remove')) {
      return const Icon(Icons.remove_circle);
    }
    return const Icon(Icons.add);
  }

  Widget buildCommandConfigTile(Map<String, dynamic> commandConfig) {
    return ExpansionTile(
      title: Text('Command Config', style: Theme.of(context).textTheme.labelLarge),
      children: [
        Table(
          children: commandConfig.entries
              .map((entry) => TableRow(children: [Text(entry.key.toString()), Text(entry.value.toString())]))
              .toList(),
        ),
      ],
    );
  }

  /// How much room the message of a progress step needs to stay readable next to its count
  static const double _minProgressMessageWidth = 120;

  /// One progress step: its message, and its count on the right where there is one. The Activity panel is only a
  /// third of the window, so on a narrow panel the count moves below the message instead of pushing the message out
  /// of the row (A1)
  Widget buildProgressStep(BiocentralCommandProgress step, {required String? count, required bool done}) {
    final Widget icon = Icon(
      done ? Icons.check_circle : Icons.more_horiz,
      size: BiocentralSizes.iconSizeSmall,
      color: done ? context.bioColors.success : Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final Widget message = Text(step.information);

    Widget withIcon(Widget content) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            icon,
            const SizedBox(width: BiocentralSpacing.s),
            Expanded(child: content),
          ],
        );

    if (count == null) {
      return withIcon(message);
    }
    final TextStyle countStyle = BiocentralTypography.helper(context);
    final Widget countText = Text(count, style: countStyle, maxLines: 1, overflow: TextOverflow.ellipsis);

    return LayoutBuilder(
      builder: (context, constraints) {
        final double countWidth = (TextPainter(
          text: TextSpan(text: count, style: countStyle),
          textDirection: Directionality.of(context),
          maxLines: 1,
        )..layout())
            .width;
        final double messageWidth =
            constraints.maxWidth - BiocentralSizes.iconSizeSmall - 2 * BiocentralSpacing.s - countWidth;
        if (messageWidth < _minProgressMessageWidth) {
          return withIcon(
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [message, countText]),
          );
        }
        return withIcon(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: message),
              const SizedBox(width: BiocentralSpacing.s),
              // The count fits: it was measured against the width this row has
              countText,
            ],
          ),
        );
      },
    );
  }

  Widget buildMetaDataTile(BiocentralCommandMetaData metaData) {
    final List<Widget> progressItems = [];

    // One line per step, with its count where there is one (W5)
    final List<BiocentralCommandProgress> steps = metaData.progressSteps();
    for (int i = 0; i < steps.length; i++) {
      final BiocentralCommandProgress step = steps[i];
      // Every step but the last one is finished; the last one only if it reports all of its items
      final bool done = i < steps.length - 1 || step.isDone() || metaData.endTime != null;
      final String? count = step.countDisplay();
      progressItems.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: BiocentralSpacing.xs, horizontal: BiocentralSpacing.l),
          child: buildProgressStep(step, count: count, done: done),
        ),
      );
    }

    final additionalMetadataEntries = <MapEntry<String, String>>[];
    additionalMetadataEntries.add(MapEntry('start_time', metaData.startTime.toString()));

    if (metaData.endTime != null) {
      additionalMetadataEntries.add(MapEntry('end_time', metaData.endTime.toString()));
    }
    final timeToExecute = metaData.timeToExecute();
    if (timeToExecute != null) {
      additionalMetadataEntries.add(MapEntry('duration', timeToExecute.dynamicTimeDisplay()));
    }

    final additionalMetadata = additionalMetadataEntries
        .map((entry) => TableRow(children: [
              Padding(
                padding: const EdgeInsets.all(BiocentralSpacing.xs),
                child: Text(entry.key),
              ),
              Padding(
                padding: const EdgeInsets.all(BiocentralSpacing.xs),
                child: Text(entry.value),
              ),
            ]))
        .toList();

    return ExpansionTile(
      title: Text('Meta Data', style: Theme.of(context).textTheme.labelLarge),
      children: [
        if (additionalMetadata.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(BiocentralSpacing.s),
            child: Table(children: additionalMetadata),
          ),
        if (additionalMetadata.isNotEmpty) const Divider(),
        if (progressItems.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: BiocentralSpacing.s, horizontal: BiocentralSpacing.s),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Command Progress:', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(
                  height: BiocentralSpacing.s,
                ),
                ...progressItems
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget buildResultTile(BiocentralCommandResult? result) {
    if (result == null) {
      return Container();
    }
    return ExpansionTile(
      title: Text('Result Data', style: Theme.of(context).textTheme.labelLarge),
      children: [
        Table(
          children: result
              .info()
              .entries
              .map((entry) => TableRow(children: [Text(entry.key.toString()), Text(entry.value.toString())]))
              .toList(),
        ),
      ],
    );
  }

  Widget buildResultVisualization(BiocentralCommandState commandState) {
    return Padding(
      padding: const EdgeInsets.only(top: BiocentralSpacing.l, bottom: BiocentralSpacing.s),
      child: InputDecorator(
        decoration: const InputDecoration(
          labelText: 'Inspect Result',
        ),
        child: commandState.visualizeResult!(commandState.currentCommandLog!),
      ),
    );
  }

  Widget buildResultDecision(BiocentralCommandBloc commandBloc, BiocentralCommandLog log) {
    final discardButton = BiocentralTooltip(
      message: 'Discard result (nothing has changed in your database)',
      child: OutlinedButton.icon(
        onPressed: () {
          commandBloc.add(BiocentralCommandDiscardResultEvent());
          setState(() {
            _hasOperatingLog = false;
          });
          onResultDecision(log, accepted: false);
        },
        icon: const Icon(Icons.not_interested),
        label: const Text('Discard', maxLines: 1, overflow: TextOverflow.ellipsis),
        style: OutlinedButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.error,
          side: BorderSide(color: Theme.of(context).colorScheme.error),
        ),
      ),
    );
    if (log.metaData.error != null) {
      return discardButton;
    }

    if (log.result == null) {
      return Container();
    }
    final acceptButton = BiocentralTooltip(
      message: 'Accept result and sync to database',
      child: FilledButton.icon(
        onPressed: () {
          // Close the panel first; saving the result (database update, views rebuild) starts on the next frame
          onResultDecision(log, accepted: true);
          runAfterRouteClosed(null, () => commandBloc.add(BiocentralCommandAcceptResultEvent()));
        },
        icon: const Icon(Icons.check),
        label: const Text('Accept', maxLines: 1, overflow: TextOverflow.ellipsis),
        style: FilledButton.styleFrom(
          backgroundColor: context.bioColors.success,
          foregroundColor: context.bioColors.onSuccess,
        ),
      ),
    );

    // Side by side while both fit, otherwise one above the other across the full width: the Activity panel is only a
    // third of the window, and two fixed-size buttons in a row overflowed it (A1)
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _decisionButtonsWidth(context)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              acceptButton,
              const SizedBox(height: BiocentralSpacing.s),
              discardButton,
            ],
          );
        }
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(child: acceptButton),
            const SizedBox(width: BiocentralSpacing.l),
            Flexible(child: discardButton),
          ],
        );
      },
    );
  }

  /// What Accept and Discard need next to each other: their labels, their icons and the button padding (A1)
  double _decisionButtonsWidth(BuildContext context) {
    final TextStyle? style = Theme.of(context).textTheme.labelLarge;
    double buttonWidth(String label) {
      final painter = TextPainter(text: TextSpan(text: label, style: style), textDirection: TextDirection.ltr)..layout();
      return painter.width + BiocentralSizes.iconSize + BiocentralSpacing.s + BiocentralSpacing.m + BiocentralSpacing.l;
    }

    return buttonWidth('Accept') + BiocentralSpacing.l + buttonWidth('Discard');
  }
}

class FadeScaleOnce extends StatefulWidget {
  final Widget child;

  const FadeScaleOnce({required this.child, super.key});

  @override
  State<FadeScaleOnce> createState() => _FadeScaleOnceState();
}

class _FadeScaleOnceState extends State<FadeScaleOnce> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );
    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: widget.child,
      ),
    );
  }
}
