import 'dart:math';

import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral_api/biocentral_api.dart';
import 'package:flutter/material.dart';

class BiocentralDiscreteSelection<T> extends StatefulWidget {
  final String title;
  final List<T> selectableValues;
  final void Function(T? value) onChangedCallback;
  final String Function(T value) displayConversion;
  final T? initialValue;
  final Axis direction;

  /// Optional: options that can't be used in the current state stay visible but disabled
  final bool Function(T value)? isOptionEnabled;

  /// Optional: why an option is disabled, shown as tooltip/subtitle and as helper text below the selection
  final String? Function(T value)? disabledReason;

  /// Optional: shown instead of the selection when there is nothing to choose from, e.g. "No campaigns yet."
  final String? emptyMessage;

  const BiocentralDiscreteSelection({
    required this.title,
    required this.selectableValues,
    required this.onChangedCallback,
    super.key,
    this.displayConversion = _defaultDisplayConversion,
    this.initialValue,
    this.direction = Axis.horizontal,
    this.isOptionEnabled,
    this.disabledReason,
    this.emptyMessage,
  });

  static String _defaultDisplayConversion(dynamic value) {
    return value.toString().capitalize();
  }

  @override
  State<BiocentralDiscreteSelection<T>> createState() => _BiocentralDiscreteSelectionState<T>();
}

class _BiocentralDiscreteSelectionState<T> extends State<BiocentralDiscreteSelection<T>> {
  T? _selection;

  @override
  void initState() {
    super.initState();
    _selection = widget.initialValue;
    _selectSingleValue();
  }

  /// A single option is shown as read-only text, so it is selected without a click
  void _selectSingleValue() {
    if (widget.selectableValues.length != 1) {
      return;
    }
    final T value = widget.selectableValues.single;
    if (_selection != value && _isEnabled(value)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) onSelection(value);
      });
    }
  }

  @override
  void didUpdateWidget(BiocentralDiscreteSelection<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialValue != oldWidget.initialValue) {
      _selection = widget.initialValue;
    }
    _selectSingleValue();
  }

  void onSelection(T? selected) {
    if (_selection != selected) {
      setState(() {
        _selection = selected;
      });
      widget.onChangedCallback(selected);
    }
  }

  bool _isEnabled(T value) => widget.isOptionEnabled?.call(value) ?? true;

  String? _reasonFor(T value) => _isEnabled(value) ? null : widget.disabledReason?.call(value);

  @override
  Widget build(BuildContext context) {
    if (widget.selectableValues.isEmpty) {
      return buildEmpty();
    }
    if (widget.selectableValues.length == 1) {
      return _withReasons(buildSingleValue());
    }
    if (widget.selectableValues.length <= Constants.discreteSelectionThreshold && widget.direction == Axis.vertical) {
      return buildVertical(); // Reasons are shown as subtitles of the radio tiles
    }
    if (widget.selectableValues.length > Constants.discreteSelectionThreshold) {
      return _withReasons(buildDropdown());
    }
    // Segmented buttons only if every label fits on one line, otherwise the dropdown
    return LayoutBuilder(
      builder: (context, constraints) => _withReasons(
        _segmentsFit(context, constraints.maxWidth) ? buildHorizontal() : buildDropdown(),
      ),
    );
  }

  // Material 3 segment metrics: horizontal padding per side and the check mark of the selected segment
  static const double _segmentPadding = BiocentralSpacing.m;
  static const double _segmentCheckWidth = 18 + BiocentralSpacing.s;

  /// Segments of a [SegmentedButton] share the width of the widest one; the InputDecorator adds its padding
  bool _segmentsFit(BuildContext context, double maxWidth) {
    if (!maxWidth.isFinite) {
      return true;
    }
    final TextStyle? style = Theme.of(context).textTheme.labelLarge;
    final TextScaler textScaler = MediaQuery.textScalerOf(context);
    double widestLabel = 0;
    for (final value in widget.selectableValues) {
      final painter = TextPainter(
        text: TextSpan(text: widget.displayConversion(value), style: style),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      widestLabel = max(widestLabel, painter.width);
      painter.dispose();
    }
    final double segmentWidth = widestLabel + 2 * _segmentPadding + _segmentCheckWidth + 1;
    final double decoratorPadding = 2 * BiocentralSpacing.l;
    return segmentWidth * widget.selectableValues.length + decoratorPadding <= maxWidth;
  }

  Widget _withReasons(Widget selection) {
    final List<String> reasons = widget.selectableValues
        .map((value) {
          final reason = _reasonFor(value);
          return reason == null ? null : '${widget.displayConversion(value)}: $reason';
        })
        .nonNulls
        .toList();
    if (reasons.isEmpty) {
      return selection;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        selection,
        const SizedBox(height: BiocentralSpacing.xs),
        ...reasons.map((reason) => Text(reason, style: BiocentralTypography.helper(context))),
      ],
    );
  }

  /// Nothing to choose from: a short message instead of an empty selection (B7). A [SegmentedButton] asserts on an
  /// empty segment list, which crashed the three Active Learning dialogs while no campaign existed
  Widget buildEmpty() {
    final Widget message = Text(
      widget.emptyMessage ?? HintTexts.noOptions,
      style: BiocentralTypography.helper(context),
    );
    if (widget.title.isEmpty) {
      return message;
    }
    return InputDecorator(
      decoration: InputDecoration(labelText: widget.title),
      child: message,
    );
  }

  /// Only one option: read-only text instead of a button that can't change anything
  Widget buildSingleValue() {
    final Widget value = Text(
      widget.displayConversion(widget.selectableValues.single),
      style: Theme.of(context).textTheme.bodyLarge,
    );
    if (widget.title.isEmpty) {
      return value;
    }
    return InputDecorator(
      decoration: InputDecoration(labelText: widget.title),
      child: value,
    );
  }

  Widget buildDropdown() {
    return BiocentralDropdownMenu<T>(
      dropdownMenuEntries: widget.selectableValues
          .map(
            (value) => DropdownMenuEntry(
              value: value,
              label: widget.displayConversion(value),
              enabled: _isEnabled(value),
            ),
          )
          .toList(),
      label: Text(widget.title),
      initialSelection: _selection,
      onSelected: onSelection,
    );
  }

  Widget buildHorizontal() {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: widget.title,
      ),
      child: SegmentedButton(
        segments: widget.selectableValues
            .map(
              (value) => ButtonSegment(
                value: value,
                label: Text(widget.displayConversion(value)),
                enabled: _isEnabled(value),
                tooltip: _reasonFor(value),
              ),
            )
            .toList(),
        selected: {_selection},
        onSelectionChanged: (selectionSet) => onSelection(selectionSet.firstOrNull),
      ),
    );
  }

  Widget buildVertical() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Flexible(
            child: Text(
              widget.title,
              softWrap: true,
              maxLines: 1,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          ...widget.selectableValues.map(
            (value) => Flexible(
              child: RadioListTile<T>(
                title: Text(widget.displayConversion(value), style: Theme.of(context).textTheme.bodyMedium),
                subtitle: _reasonFor(value) == null
                    ? null
                    : Text(_reasonFor(value)!, style: BiocentralTypography.helper(context)),
                value: value,
                dense: true,
                groupValue: _selection,
                activeColor: Theme.of(context).colorScheme.primary,
                onChanged: _isEnabled(value) ? onSelection : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
