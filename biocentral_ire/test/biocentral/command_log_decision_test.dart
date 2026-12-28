import 'package:biocentral/biocentral/bloc/biocentral_command_log_bloc.dart';
import 'package:biocentral/biocentral/bloc/biocentral_sidebar_bloc.dart';
import 'package:biocentral/biocentral/presentation/displays/biocentral_command_log_display.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/domain/biocentral_command_log_repository.dart';
import 'package:event_bus/event_bus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

/// A command that finishes right away, so the Activity panel shows a result waiting for Accept or Discard
class _FinishedCommand extends BiocentralCommand<String> {
  /// Named like the real command, so the panel shows "Calculate splits"
  @override
  String get typeName => 'CalculateSplitsCommand';

  @override
  Stream<BiocentralCommandLog<String>> execute() async* {
    BiocentralCommandLog<String> log = initLog();
    yield log = log.logProgress(
      progress: const BiocentralCommandProgress(
        information: 'Calculating splits: grouped by an existing clustering, seed 42..',
        current: 3924,
        total: 3924,
        unit: 'sequences',
      ),
    );
    yield log.finish(
      result: BiocentralCommandResult('splits', const {}),
      finalProgress: const BiocentralCommandProgress(information: 'Splits calculated', current: 1, total: 1),
    );
  }

  @override
  Map<String, dynamic> getConfigMap() => {'split_method': 'existingCluster', 'seed': 42};

  @override
  void acceptResult(BiocentralCommandLog? resultLog) {}
}

/// A1: the accept screen of a finished command, at the width the Activity panel actually has (a third of the window)
void main() {
  Future<List<Object>> pumpFinishedCommand(WidgetTester tester, double windowWidth) async {
    await tester.binding.setSurfaceSize(Size(windowWidth, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final projectRepository = BiocentralProjectRepository('');
    final logRepository = BiocentralCommandLogRepository(projectRepository);
    final commandBloc = BiocentralCommandBloc(EventBus(), logRepository);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: commandBloc),
          BlocProvider(create: (_) => BiocentralCommandLogBloc(logRepository)),
          BlocProvider(create: (_) => BiocentralSideBarBloc()),
        ],
        child: MaterialApp(
          theme: BiocentralStyle.lightTheme,
          home: Scaffold(
            body: SizedBox(
              width: windowWidth / 3,
              height: 900,
              child: const BiocentralCommandLogView(),
            ),
          ),
        ),
      ),
    );

    commandBloc.add(
      BiocentralCommandExecuteEvent(
        command: _FinishedCommand(),
        visualizeResult: (log) => const Text('Result'),
        autoAccept: false,
      ),
    );
    await tester.pumpAndSettle();
    // Logging a command schedules the project auto-save, whose timer would outlive the test
    await tester.pump(Constants.autoSaveDebounceTime + const Duration(seconds: 1));

    final List<Object> exceptions = [];
    for (Object? exception = tester.takeException(); exception != null; exception = tester.takeException()) {
      exceptions.add(exception);
    }
    return exceptions;
  }

  for (final double windowWidth in [1600, 1400, 1152, 1000, 800, 600, 500, 400]) {
    testWidgets('the accept screen does not overflow at a window of $windowWidth px', (tester) async {
      final exceptions = await pumpFinishedCommand(tester, windowWidth);

      expect(find.text('Accept'), findsOneWidget, reason: 'the result should be waiting for a decision');
      expect(exceptions, isEmpty, reason: 'overflow in the accept screen at $windowWidth px: $exceptions');
    });
  }

  testWidgets('Accept and Discard stay side by side while both fit', (tester) async {
    await pumpFinishedCommand(tester, 1600);

    final Rect accept = tester.getRect(find.text('Accept'));
    final Rect discard = tester.getRect(find.text('Discard'));
    expect(discard.left, greaterThan(accept.left));
    expect(discard.top, accept.top, reason: 'both buttons should share the line');
  });

  testWidgets('Discard moves below Accept when the panel is too narrow for both', (tester) async {
    // Narrow enough that the two buttons cannot share the line in any font, the test font included
    await pumpFinishedCommand(tester, 500);

    final Rect accept = tester.getRect(find.text('Accept'));
    final Rect discard = tester.getRect(find.text('Discard'));
    expect(discard.top, greaterThan(accept.top), reason: 'Discard should be on its own line');
  });
}
