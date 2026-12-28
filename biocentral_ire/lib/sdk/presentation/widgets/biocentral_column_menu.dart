import 'package:flutter/material.dart';
import 'package:pluto_grid/pluto_grid.dart';

/// Sorting entries that the column menu of pluto_grid does not have (B4)
enum BiocentralSortMenuItem { ascending, descending, clearSort }

/// The column menu behind the icon in a table header, with sorting added.
///
/// Participants clicked that icon expecting to sort and filter the column. Filtering was already there; sorting only
/// happened when the column *title* was clicked, which nothing announced. The entries below put it where it was
/// looked for (B4). Everything else is the menu of pluto_grid, unchanged
class BiocentralColumnMenuDelegate implements PlutoColumnMenuDelegate<Object> {
  const BiocentralColumnMenuDelegate();

  static const PlutoColumnMenuDelegateDefault _defaultDelegate = PlutoColumnMenuDelegateDefault();

  @override
  List<PopupMenuEntry<Object>> buildMenuItems({
    required PlutoGridStateManager stateManager,
    required PlutoColumn column,
  }) {
    final TextStyle style = TextStyle(color: stateManager.style.cellTextStyle.color, fontSize: 13);
    return [
      if (column.enableSorting) ...[
        PopupMenuItem<Object>(
          value: BiocentralSortMenuItem.ascending,
          height: 36,
          child: Text('Sort ascending', style: style),
        ),
        PopupMenuItem<Object>(
          value: BiocentralSortMenuItem.descending,
          height: 36,
          child: Text('Sort descending', style: style),
        ),
        PopupMenuItem<Object>(
          value: BiocentralSortMenuItem.clearSort,
          height: 36,
          enabled: !column.sort.isNone,
          child: Text('Clear sorting', style: style),
        ),
      ],
      ..._defaultDelegate.buildMenuItems(stateManager: stateManager, column: column),
    ];
  }

  @override
  void onSelected({
    required BuildContext context,
    required PlutoGridStateManager stateManager,
    required PlutoColumn column,
    required bool mounted,
    required Object? selected,
  }) {
    switch (selected) {
      case BiocentralSortMenuItem.ascending:
        stateManager.sortAscending(column);
      case BiocentralSortMenuItem.descending:
        stateManager.sortDescending(column);
      case BiocentralSortMenuItem.clearSort:
        stateManager.sortBySortIdx(column);
      case final PlutoGridColumnMenuItem item:
        _defaultDelegate.onSelected(
          context: context,
          stateManager: stateManager,
          column: column,
          mounted: mounted,
          selected: item,
        );
      default:
        break;
    }
  }
}

/// Grid configuration for the tables of the app. Only the header icon is set: it is a disabled [IconButton] inside
/// pluto_grid, so it is painted as if it did nothing, while the tap is handled around it. A filled icon in the app's
/// own icon colour reads as a control (B4). The rest of the grid styling is left to the package
PlutoGridConfiguration biocentralGridConfiguration(BuildContext context) {
  return PlutoGridConfiguration(
    style: PlutoGridStyleConfig(
      columnContextIcon: Icons.arrow_drop_down_circle,
      iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}
