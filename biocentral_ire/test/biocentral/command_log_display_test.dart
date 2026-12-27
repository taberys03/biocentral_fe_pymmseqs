import 'package:biocentral/biocentral/bloc/biocentral_command_log_bloc.dart';
import 'package:biocentral/biocentral/bloc/biocentral_sidebar_bloc.dart';
import 'package:biocentral/biocentral/presentation/displays/biocentral_command_log_display.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/domain/biocentral_command_log_repository.dart';
import 'package:event_bus/event_bus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

/// B5: the panel scrolls to its newest entry when it opens, but an empty panel has no scroll view at all
void main() {
  testWidgets('opening the Activity panel with no entries does not throw', (tester) async {
    final projectRepository = BiocentralProjectRepository('');
    final logRepository = BiocentralCommandLogRepository(projectRepository);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => BiocentralCommandBloc(EventBus(), logRepository)),
          BlocProvider(create: (_) => BiocentralCommandLogBloc(logRepository)),
          BlocProvider(create: (_) => BiocentralSideBarBloc()),
        ],
        child: MaterialApp(
          theme: BiocentralStyle.lightTheme,
          home: const Scaffold(
            body: SizedBox(width: 400, height: 600, child: BiocentralCommandLogView()),
          ),
        ),
      ),
    );
    // The scroll-to-newest callback runs one frame after the panel is built
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(tester.takeException(), isNull);
  });
}
