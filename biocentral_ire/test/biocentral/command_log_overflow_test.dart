import 'package:biocentral/biocentral/bloc/biocentral_command_log_bloc.dart';
import 'package:biocentral/biocentral/bloc/biocentral_sidebar_bloc.dart';
import 'package:biocentral/biocentral/presentation/displays/biocentral_command_log_display.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/domain/biocentral_command_log_repository.dart';
import 'package:event_bus/event_bus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

/// A1: the Activity panel is a third of the window, so its progress lines have to hold at small widths
void main() {
  const String longMessage = 'Calculating splits with method SplitSetGenerationMethod.existingCluster and seed 42..';

  BiocentralCommandLog buildLog() {
    BiocentralCommandLog log = BiocentralCommandLog.initialize(
      commandName: 'CalculateSplitsCommand',
      commandConfig: {'split_method': 'existingCluster', 'seed': 42},
      startTime: DateTime.now(),
    );
    log = log.logProgress(
      progress: const BiocentralCommandProgress(
        information: longMessage,
        current: 3924,
        total: 3924,
        unit: 'sequences',
      ),
    );
    return log.finish(
      result: BiocentralCommandResult(null, const {}),
      finalProgress: const BiocentralCommandProgress(information: 'Splits calculated', current: 1, total: 1),
    );
  }

  /// The panel is a third of the window, so [windowWidth] is divided here the same way
  Future<List<Object>> pumpPanel(WidgetTester tester, double windowWidth) async {
    await tester.binding.setSurfaceSize(Size(windowWidth, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final projectRepository = BiocentralProjectRepository('');
    final logRepository = BiocentralCommandLogRepository(projectRepository);
    logRepository.logCommand(buildLog());

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => BiocentralCommandBloc(EventBus(), logRepository)),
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
    await tester.pumpAndSettle();

    // Open the command, then its progress steps
    await tester.tap(find.text('Calculate splits'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Meta Data'));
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
    testWidgets('a long progress message does not overflow at a window of $windowWidth px', (tester) async {
      final exceptions = await pumpPanel(tester, windowWidth);
      expect(exceptions, isEmpty, reason: 'overflow in the Activity panel at $windowWidth px: $exceptions');
    });
  }

  testWidgets('the message and its count stay on one line while there is room', (tester) async {
    // Wide enough that the count fits next to the message in any font, the test font included
    await pumpPanel(tester, 4000);

    final Rect message = tester.getRect(find.text(longMessage));
    final Rect count = tester.getRect(find.text('3924/3924 sequences'));
    expect(count.left, greaterThan(message.left), reason: 'the count should sit to the right of the message');
    expect(count.top, lessThan(message.bottom), reason: 'the count should share the line with the message');
  });

  testWidgets('the count moves below the message when the panel is narrow', (tester) async {
    await pumpPanel(tester, 600);

    final Rect message = tester.getRect(find.text(longMessage));
    final Rect count = tester.getRect(find.text('3924/3924 sequences'));
    expect(count.top, greaterThanOrEqualTo(message.bottom), reason: 'the count should be on its own line');
    expect(count.left, message.left, reason: 'the count should line up with the message');
  });
}
