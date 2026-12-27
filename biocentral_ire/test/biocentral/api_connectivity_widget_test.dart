import 'package:biocentral/biocentral/presentation/widgets/biocentral_api_connectivity_widget.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/domain/biocentral_api_repository.dart';
import 'package:biocentral_api/biocentral_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAPIRepository extends Mock implements BiocentralAPIRepository {}

/// B8: without the label, the state must still be readable without hovering, so the icon shape carries it too
void main() {
  Future<void> pumpWidget(WidgetTester tester, {required bool healthy, required bool showLabel}) async {
    final repository = _MockAPIRepository();
    final health = [BiocentralAPIHealth(url: 'http://localhost:9540', healthy: healthy, version: '1.0.0')];
    when(() => repository.currentHealth).thenReturn(health);
    when(() => repository.healthStatusStream).thenAnswer((_) => Stream.value(health));

    await tester.pumpWidget(
      RepositoryProvider<BiocentralAPIRepository>.value(
        value: repository,
        child: MaterialApp(
          theme: BiocentralStyle.lightTheme,
          home: Scaffold(body: BiocentralAPIConnectivityWidget(showLabel: showLabel)),
        ),
      ),
    );
    await tester.pump();
  }

  Icon findIcon(WidgetTester tester) => tester.widget<Icon>(find.byType(Icon));

  group('the two states differ in shape, not only in colour', () {
    testWidgets('connected', (tester) async {
      await pumpWidget(tester, healthy: true, showLabel: false);

      expect(findIcon(tester).icon, Icons.cloud_done);
      expect(find.byIcon(Icons.cloud_off), findsNothing);
    });

    testWidgets('not connected', (tester) async {
      await pumpWidget(tester, healthy: false, showLabel: false);

      expect(findIcon(tester).icon, Icons.cloud_off);
      expect(find.byIcon(Icons.cloud_done), findsNothing);
    });

    testWidgets('the icons differ with the label as well', (tester) async {
      await pumpWidget(tester, healthy: true, showLabel: true);
      expect(findIcon(tester).icon, Icons.cloud_done);

      await pumpWidget(tester, healthy: false, showLabel: true);
      expect(findIcon(tester).icon, Icons.cloud_off);
    });

    testWidgets('the colours still differ too', (tester) async {
      await pumpWidget(tester, healthy: true, showLabel: false);
      final connected = findIcon(tester).color;

      await pumpWidget(tester, healthy: false, showLabel: false);
      final notConnected = findIcon(tester).color;

      expect(connected, isNotNull);
      expect(connected, isNot(notConnected));
    });
  });

  group('the label', () {
    testWidgets('is shown when there is room', (tester) async {
      await pumpWidget(tester, healthy: false, showLabel: true);

      expect(find.text('Biocentral API - Not connected'), findsOneWidget);
    });

    testWidgets('is dropped in the narrow layout, but the state stays in the tooltip and for screen readers',
        (tester) async {
      await pumpWidget(tester, healthy: false, showLabel: false);

      expect(find.text('Biocentral API - Not connected'), findsNothing);
      expect(findIcon(tester).semanticLabel, 'Biocentral API - Not connected');
      final tooltip = tester.widget<Tooltip>(find.byType(Tooltip));
      expect(tooltip.message, startsWith('Biocentral API - Not connected'));
    });
  });
}
