import 'package:biocentral/sdk/presentation/widgets/biocentral_column_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pluto_grid/pluto_grid.dart';

/// B4: participants clicked the icon in the table header expecting to sort and filter. The menu behind it had no
/// sorting; sorting only happened on the column title, which nothing announced
void main() {
  PlutoGridStateManager? stateManager;

  List<PlutoColumn> columns() => [
        PlutoColumn(title: 'Protein ID', field: 'id', type: PlutoColumnType.text()),
      ];

  List<PlutoRow> rows() => [
        for (final id in ['C', 'A', 'B']) PlutoRow(cells: {'id': PlutoCell(value: id)}),
      ];

  Future<void> pumpGrid(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    stateManager = null;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => PlutoGrid(
              columns: columns(),
              rows: rows(),
              columnMenuDelegate: const BiocentralColumnMenuDelegate(),
              configuration: biocentralGridConfiguration(context),
              onLoaded: (event) => stateManager = event.stateManager,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The header icon, which pluto_grid renders as a disabled IconButton inside a Listener
  Future<void> openColumnMenu(WidgetTester tester) async {
    await tester.tap(find.byType(IconButton).first, warnIfMissed: false);
    await tester.pumpAndSettle();
  }

  List<String> idsInOrder() => stateManager!.rows.map((row) => row.cells['id']!.value.toString()).toList();

  testWidgets('the column menu offers sorting next to the filter entries', (tester) async {
    await pumpGrid(tester);
    await openColumnMenu(tester);

    expect(find.text('Sort ascending'), findsOneWidget);
    expect(find.text('Sort descending'), findsOneWidget);
    expect(find.text('Clear sorting'), findsOneWidget);
    // The entries of pluto_grid are still there
    expect(find.text('Set filter'), findsOneWidget);
  });

  testWidgets('sorting from the menu sorts the rows', (tester) async {
    await pumpGrid(tester);
    expect(idsInOrder(), ['C', 'A', 'B']);

    await openColumnMenu(tester);
    await tester.tap(find.text('Sort ascending'));
    await tester.pumpAndSettle();
    expect(idsInOrder(), ['A', 'B', 'C']);

    await openColumnMenu(tester);
    await tester.tap(find.text('Sort descending'));
    await tester.pumpAndSettle();
    expect(idsInOrder(), ['C', 'B', 'A']);
  });

  testWidgets('clearing the sorting brings back the original order', (tester) async {
    await pumpGrid(tester);
    await openColumnMenu(tester);
    await tester.tap(find.text('Sort ascending'));
    await tester.pumpAndSettle();

    await openColumnMenu(tester);
    await tester.tap(find.text('Clear sorting'));
    await tester.pumpAndSettle();
    expect(idsInOrder(), ['C', 'A', 'B']);
  });

  testWidgets('clearing is offered only once something is sorted', (tester) async {
    await pumpGrid(tester);
    await openColumnMenu(tester);
    expect(tester.widget<PopupMenuItem<Object>>(find.widgetWithText(PopupMenuItem<Object>, 'Clear sorting')).enabled,
        isFalse);
    await tester.tap(find.text('Sort ascending'));
    await tester.pumpAndSettle();

    await openColumnMenu(tester);
    expect(tester.widget<PopupMenuItem<Object>>(find.widgetWithText(PopupMenuItem<Object>, 'Clear sorting')).enabled,
        isTrue);
  });
}
