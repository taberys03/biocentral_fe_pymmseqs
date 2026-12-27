import 'package:biocentral/sdk/presentation/widgets/biocentral_command_tab_bar.dart';
import 'package:biocentral/sdk/presentation/widgets/biocentral_tooltip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final TabController _controller = TabController(length: 1, vsync: const TestVSync());

void main() {
  const tab = Tab(text: 'Data', icon: Icon(Icons.table_chart_outlined));

  test('a tooltip around a tab keeps the height of the tab row (W2)', () {
    // TabBar reads the height of its tabs from PreferredSizeWidget: a plain wrapper would shrink a tab with
    // text and icon from 72 to 46 px and change its padding
    const wrapped = BiocentralTabTooltip(message: 'Load your proteins.', tab: tab);
    expect(wrapped.preferredSize, tab.preferredSize);
    expect(
      BiocentralCommandTabBar(tabs: const [wrapped], controller: _controller).preferredSize,
      BiocentralCommandTabBar(tabs: const [tab], controller: _controller).preferredSize,
    );
  });

  testWidgets('shows the tabs and the trailing Activity button side by side (W4)', (tester) async {
    final controller = TabController(length: 2, vsync: tester);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            bottom: BiocentralCommandTabBar(
              controller: controller,
              tabs: const [
                BiocentralTabTooltip(message: 'Load your proteins.', tab: tab),
                Tab(text: 'Models', icon: Icon(Icons.model_training)),
              ],
              trailing: FilledButton.tonalIcon(
                  onPressed: () {}, icon: const Icon(Icons.history), label: const Text('Activity')),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Data'), findsOneWidget);
    expect(find.text('Activity'), findsOneWidget);
    // The button sits right of the tabs and is no tab: tapping it must not change the selection
    expect(tester.getCenter(find.text('Activity')).dx, greaterThan(tester.getCenter(find.text('Models')).dx));
    await tester.tap(find.text('Activity'));
    await tester.pumpAndSettle();
    expect(controller.index, 0);
    expect(tester.takeException(), isNull);
  });
}
