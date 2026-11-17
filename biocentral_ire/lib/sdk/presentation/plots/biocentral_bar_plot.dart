import 'dart:math' as math;

import 'package:biocentral/sdk/util/constants.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';

import 'package:biocentral/sdk/presentation/plots/biocentral_plot_axes.dart';
import 'package:biocentral/sdk/presentation/style/biocentral_colors.dart';
import 'package:biocentral/sdk/presentation/style/biocentral_spacing.dart';

class BiocentralBarPlotData {
  // (Name, Mean, Error)
  final List<(String, double, double?, double?)> _data;

  BiocentralBarPlotData.withoutErrors(Map<String, double> data)
      : _data = data.entries.map((entry) => (entry.key, entry.value, null, null)).toList();

  BiocentralBarPlotData.withErrors(this._data);

  BiocentralBarPlotData sorted() {
    final sortedData = _data.sorted((a, b) => b.$2.compareTo(a.$2));
    return BiocentralBarPlotData.withErrors(sortedData);
  }

  double maxY() {
    // Get maximum with error range
    return _data.map((item) => item.$2 + (item.$3 ?? 0.0)).reduce(math.max);
  }

  int get length => _data.length;

  (String, double, double?, double?) operator [](int index) => _data[index];

  Iterable<(int, (String, double, double?, double?))> indexed() => _data.indexed;
}

class _TooltipData {
  final Offset position;
  final String label;
  final double value;
  final double? lower;
  final double? upper;

  _TooltipData(this.position, this.label, this.value, this.lower, this.upper);

  String getTooltipText() {
    String text = '$label\n'
        'Value: ${value.toStringAsFixed(Constants.maxDoublePrecision)}';
    if (lower != null && upper != null) {
      text += '\n\nUpper: ${upper?.toStringAsFixed(Constants.maxDoublePrecision)}';
      text += '\nLower: ${lower?.toStringAsFixed(Constants.maxDoublePrecision)}';
    }
    return text;
  }
}

class BiocentralBarPlot extends StatefulWidget {
  final BiocentralBarPlotData data;
  final String xAxisLabel;
  final String yAxisLabel;

  /// Optional hard limit for x labels in characters; otherwise labels are only shortened if they don't fit the bar
  final int? maxLabelLength;
  final (double?, double?) bounds;

  BiocentralBarPlot({
    required BiocentralBarPlotData data,
    super.key,
    this.xAxisLabel = '',
    this.yAxisLabel = '',
    this.maxLabelLength,
    this.bounds = (null, null),
  }) : data = data.sorted();

  @override
  State<BiocentralBarPlot> createState() => _BiocentralBarPlotState();
}

class _BiocentralBarPlotState extends State<BiocentralBarPlot> {
  _TooltipData? tooltipData;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final Size size = Size(constraints.maxWidth, constraints.maxHeight);
        final axes = BiocentralPlotAxes.fromTheme(context, xTitle: widget.xAxisLabel, yTitle: widget.yAxisLabel);
        final yScale = BiocentralAxisScale.nice(0, widget.bounds.$2 ?? widget.data.maxY(), includeZero: true);
        final Rect plot = axes.plotRect(size, yScale);
        return MouseRegion(
          onHover: (event) {
            // Update tooltip data based on mouse position
            final RenderBox box = context.findRenderObject() as RenderBox;
            final localPosition = box.globalToLocal(event.position);
            final tooltipInfo = _getTooltipData(localPosition, plot);
            setState(() {
              tooltipData = tooltipInfo;
            });
          },
          onExit: (event) {
            setState(() {
              tooltipData = null;
            });
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              CustomPaint(
                size: size,
                painter: _BarPlotPainter(
                  widget.data,
                  widget.maxLabelLength,
                  tooltipData,
                  axes,
                  yScale,
                  plot,
                  context.bioColors.plotSeries.first,
                ),
              ),
              if (tooltipData != null)
                Positioned(
                  left: tooltipData!.position.dx,
                  top: tooltipData!.position.dy - 40, // Offset above the cursor
                  child: Container(
                    padding: const EdgeInsets.all(BiocentralSpacing.s),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.inverseSurface,
                      borderRadius: BorderRadius.circular(BiocentralRadius.s),
                    ),
                    child: Text(
                      tooltipData?.getTooltipText() ?? '',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onInverseSurface,
                          ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  _TooltipData? _getTooltipData(Offset localPosition, Rect plot) {
    // Check if we're within the plot area
    if (!plot.contains(localPosition)) {
      return null;
    }
    final slotWidth = plot.width / widget.data.length;

    // Calculate which bar we're hovering over
    final barIndex = ((localPosition.dx - plot.left) / slotWidth).floor();
    if (barIndex >= 0 && barIndex < widget.data.length) {
      final data = widget.data[barIndex];
      return _TooltipData(
        localPosition,
        data.$1, // Full label, also when the axis label is shortened
        data.$2,
        data.$3,
        data.$4,
      );
    }
    return null;
  }
}

class _BarPlotPainter extends CustomPainter {
  final BiocentralBarPlotData data;
  final int? maxLabelLength;

  final _TooltipData? tooltipData;

  final BiocentralPlotAxes axes;
  final BiocentralAxisScale yScale;
  final Rect plot;
  final Color barColor;

  _BarPlotPainter(
    this.data,
    this.maxLabelLength,
    this.tooltipData,
    this.axes,
    this.yScale,
    this.plot,
    this.barColor,
  );

  Color get axisColor => axes.axisColor;

  @override
  void paint(Canvas canvas, Size size) {
    final double slotWidth = plot.width / data.length;

    axes.drawAxisLines(canvas, plot);

    _drawBars(canvas, slotWidth);

    _drawXAxisLabels(canvas, slotWidth);

    axes.drawYTicks(canvas, plot, yScale);

    axes.drawTitles(canvas, size, plot);
  }

  /// Canvas y of [value], clamped to the plot area
  double _toY(double value) => (plot.bottom - yScale.normalize(value.abs()) * plot.height).clamp(plot.top, plot.bottom);

  void _drawBars(Canvas canvas, double slotWidth) {
    // Error bars paint
    final Paint errorBarPaint = Paint()
      ..color = axisColor
      ..strokeWidth = 1.5;

    for (final dataPoint in data.indexed()) {
      final int i = dataPoint.$1;
      final double value = dataPoint.$2.$2; // TODO All values are displayed as positive at the moment
      final Rect rect = Rect.fromLTRB(
        plot.left + i * slotWidth,
        _toY(value),
        plot.left + i * slotWidth + slotWidth * 0.8, // Leave some space between bars
        plot.bottom,
      );

      // Change color if this bar is being hovered
      final bool isHovered = tooltipData != null && tooltipData!.label == data[i].$1;
      final color = isHovered ? barColor.withValues(alpha: 0.7) : barColor;
      canvas.drawRect(rect, Paint()..color = color);

      final lowerBound = dataPoint.$2.$3;
      final upperBound = dataPoint.$2.$4;

      if (lowerBound != null && upperBound != null) {
        final double barCenterX = plot.left + i * slotWidth + (slotWidth * 0.4);
        final double lowerY = _toY(lowerBound);
        final double upperY = _toY(upperBound);

        // Vertical line (from lower bound to upper bound)
        canvas.drawLine(Offset(barCenterX, upperY), Offset(barCenterX, lowerY), errorBarPaint);

        // Upper bound horizontal line
        canvas.drawLine(Offset(barCenterX - 5, upperY), Offset(barCenterX + 5, upperY), errorBarPaint);

        // Lower bound horizontal line
        canvas.drawLine(Offset(barCenterX - 5, lowerY), Offset(barCenterX + 5, lowerY), errorBarPaint);
      }
    }
  }

  void _drawXAxisLabels(Canvas canvas, double slotWidth) {
    for (int i = 0; i < data.length; i++) {
      String label = data[i].$1;
      if (maxLabelLength != null && label.length > maxLabelLength!) {
        label = '${label.substring(0, maxLabelLength)}…';
      }
      // Shortened only if it doesn't fit the bar; the tooltip shows the full label
      label = axes.fitLabel(label, slotWidth - BiocentralPlotAxes.gap);
      axes.drawXLabel(canvas, plot, plot.left + (i + 0.4) * slotWidth, label);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    if (oldDelegate is _BarPlotPainter) {
      return oldDelegate.tooltipData != tooltipData ||
          oldDelegate.axisColor != axisColor ||
          oldDelegate.plot != plot ||
          oldDelegate.data != data;
    }
    return true;
  }
}
