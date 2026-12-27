import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final Finder _segmentedButton = find.byWidgetPredicate((widget) => widget is SegmentedButton);

/// B7: an empty option list must never reach the SegmentedButton, which asserts on zero segments.
/// This crashed Run iteration, Add lab results and Export while no campaign existed.
void main() {
  Future<void> pumpSelection(
    WidgetTester tester, {
    required List<String> values,
    Axis direction = Axis.horizontal,
    String? emptyMessage,
    void Function(String? value)? onChanged,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: BiocentralStyle.lightTheme,
        home: Scaffold(
          body: BiocentralDiscreteSelection<String>(
            title: 'Campaign',
            selectableValues: values,
            direction: direction,
            emptyMessage: emptyMessage,
            displayConversion: (value) => value,
            onChangedCallback: onChanged ?? (_) {},
          ),
        ),
      ),
    );
    await tester.pump();
  }

  group('no options', () {
    // The three variants the widget can pick: segmented (horizontal), radio tiles (vertical), dropdown (many values)
    for (final direction in [Axis.horizontal, Axis.vertical]) {
      testWidgets('does not crash and shows the default message ($direction)', (tester) async {
        await pumpSelection(tester, values: const [], direction: direction);

        expect(tester.takeException(), isNull);
        expect(_segmentedButton, findsNothing);
        expect(find.text(HintTexts.noOptions), findsOneWidget);
        // The title stays, so the form still reads as a field
        expect(find.text('Campaign'), findsOneWidget);
      });
    }

    testWidgets('shows a caller message instead of the default', (tester) async {
      await pumpSelection(tester, values: const [], emptyMessage: HintTexts.noCampaigns);

      expect(tester.takeException(), isNull);
      expect(find.text(HintTexts.noCampaigns), findsOneWidget);
      expect(find.text(HintTexts.noOptions), findsNothing);
    });

    testWidgets('selects nothing', (tester) async {
      final List<String?> selections = [];
      await pumpSelection(tester, values: const [], onChanged: selections.add);
      await tester.pump(const Duration(milliseconds: 100));

      expect(selections, isEmpty);
    });
  });

  group('with options', () {
    testWidgets('one option is shown as read-only text and selected on its own', (tester) async {
      final List<String?> selections = [];
      await pumpSelection(tester, values: const ['Campaign A'], onChanged: selections.add);
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Campaign A'), findsOneWidget);
      expect(_segmentedButton, findsNothing);
      expect(selections, ['Campaign A']);
    });

    testWidgets('several options are still shown as a selection', (tester) async {
      await pumpSelection(tester, values: const ['A', 'B', 'C']);

      expect(tester.takeException(), isNull);
      expect(find.text(HintTexts.noOptions), findsNothing);
      expect(_segmentedButton, findsOneWidget);
    });
  });
}
