import 'package:biocentral/sdk/util/constants.dart';
import 'package:flutter/material.dart';

class BiocentralDropdownMenu<T> extends StatefulWidget {
  final TextEditingController? controller;
  final List<DropdownMenuEntry<T>> dropdownMenuEntries;
  final Widget label;

  final T? initialSelection;
  final void Function(T?)? onSelected;

  /// Search field with filtering; defaults to on only for long lists
  final bool? enableSearch;

  const BiocentralDropdownMenu({
    required this.dropdownMenuEntries,
    required this.label,
    required this.onSelected,
    this.initialSelection,
    this.controller,
    this.enableSearch,
    super.key,
  });

  @override
  State<BiocentralDropdownMenu> createState() => _BiocentralDropdownMenuState<T>();
}

class _BiocentralDropdownMenuState<T> extends State<BiocentralDropdownMenu<T>> {
  TextEditingController? _textEditingController;

  @override
  void initState() {
    super.initState();
    _textEditingController = widget.controller ?? TextEditingController();
    _showSelectionLabel();
  }

  @override
  void didUpdateWidget(BiocentralDropdownMenu<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Selection set from outside (e.g. a default applied later)
    if (widget.initialSelection != oldWidget.initialSelection) {
      _showSelectionLabel();
    }
  }

  /// Shows the label of the selected entry instead of the value's toString()
  void _showSelectionLabel() {
    if (widget.initialSelection == null) {
      return;
    }
    final entry = widget.dropdownMenuEntries.where((entry) => entry.value == widget.initialSelection).firstOrNull;
    _textEditingController?.text = entry?.label ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final bool searchable =
        widget.enableSearch ?? widget.dropdownMenuEntries.length > Constants.dropdownSearchThreshold;
    return DropdownMenu<T>(
      expandedInsets: EdgeInsets.zero,
      controller: _textEditingController,
      leadingIcon: searchable ? const Icon(Icons.search) : null,
      enableSearch: searchable,
      // Without search, the field is read-only and opens the list on click
      requestFocusOnTap: searchable ? null : false,
      label: widget.label,
      initialSelection: widget.initialSelection,
      dropdownMenuEntries: widget.dropdownMenuEntries,
      onSelected: widget.onSelected,
    );
  }
}
