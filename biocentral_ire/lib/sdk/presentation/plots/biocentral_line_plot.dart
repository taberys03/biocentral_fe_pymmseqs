import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:biocentral/sdk/presentation/plots/biocentral_plot_axes.dart';
import 'package:biocentral/sdk/presentation/style/biocentral_colors.dart';

class BiocentralLinePlot extends StatelessWidget {
  final Map<String, List<double>> data;
  final List<Color>? colors;

  const BiocentralLinePlot({
    required this.data,
    super.key,
    this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return CustomPaint(
          size: Size(constraints.maxWidth, constraints.maxHeight),
          painter: _LinePlotPainter(
            data,
            colors ?? context.bioColors.plotSeries,
            BiocentralPlotAxes.fromTheme(context, xTitle: 'Epoch', yTitle: 'Loss'),
          ),
        );
      },
    );
  }
}

class _LinePlotPainter extends CustomPainter {
  final Map<String, List<double>> data;
  final List<Color> colors;
  final BiocentralPlotAxes axes;

  TextStyle get plotTextStyle => axes.tickStyle;
  Color get axisColor => axes.axisColor;

  _LinePlotPainter(this.data, this.colors, this.axes);

  @override
  void paint(Canvas canvas, Size size) {
    // Calculate metrics
    int maxEpoch = 0;
    double minValue = double.infinity;
    double maxValue = double.negativeInfinity;

    data.forEach((key, values) {
      maxEpoch = math.max(maxEpoch, values.length);
      minValue = math.min(minValue, values.reduce(math.min));
      maxValue = math.max(maxValue, values.reduce(math.max));
    });

    final xScale = BiocentralAxisScale.nice(0, maxEpoch.toDouble(), integerSteps: true);
    final yScale = BiocentralAxisScale.nice(minValue, maxValue);
    final Rect plot = axes.plotRect(size, yScale);

    // Draw lines
    data.forEach((key, values) {
      drawLine(
        canvas,
        plot,
        xScale,
        yScale,
        values,
        colors[data.keys.toList().indexOf(key) % colors.length],
      );
    });

    // Draw axes, ticks and titles
    axes.drawAxisLines(canvas, plot);
    axes.drawXTicks(canvas, plot, xScale);
    axes.drawYTicks(canvas, plot, yScale);
    axes.drawTitles(canvas, size, plot);

    // Draw legend
    drawLegend(canvas, size);
  }

  void drawLine(
    Canvas canvas,
    Rect plot,
    BiocentralAxisScale xScale,
    BiocentralAxisScale yScale,
    List<double> values,
    Color color,
  ) {
    final Paint linePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final Path path = Path();
    bool isFirst = true;

    for (final rec in values.indexed) {
      final int epoch = rec.$1;
      final double value = rec.$2;
      final double x = plot.left + xScale.normalize(epoch.toDouble()) * plot.width;
      final double y = plot.bottom - yScale.normalize(value) * plot.height;

      if (isFirst) {
        path.moveTo(x, y);
        isFirst = false;
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(path, linePaint);
  }

  void drawLegend(Canvas canvas, Size size) {
    final double legendX = size.width - 150;
    final double legendY = 20;
    final double itemHeight = 20;

    data.keys.toList().asMap().forEach((index, key) {
      canvas.drawLine(
        Offset(legendX, legendY + index * itemHeight),
        Offset(legendX + 30, legendY + index * itemHeight),
        Paint()
          ..color = colors[index % colors.length]
          ..strokeWidth = 2,
      );
      final textPainter = TextPainter(
        text: TextSpan(text: key, style: plotTextStyle),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(legendX + 35, legendY + index * itemHeight - 6));
    });
  }

  @override
  // Repaint only when the theme changes (e.g. light/dark toggle)
  bool shouldRepaint(covariant _LinePlotPainter oldDelegate) => oldDelegate.axisColor != axisColor;
}
