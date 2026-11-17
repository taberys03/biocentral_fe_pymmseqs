import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:biocentral/sdk/presentation/plots/biocentral_plot_axes.dart';
import 'package:biocentral/sdk/presentation/style/biocentral_colors.dart';

class BiocentralHistogramKDEPlot extends StatelessWidget {
  final List<double> data;
  final int bins;
  final double bandwidth;

  const BiocentralHistogramKDEPlot({
    required this.data,
    super.key,
    this.bins = 20,
    this.bandwidth = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return CustomPaint(
          size: Size(constraints.maxWidth, constraints.maxHeight),
          painter: _HistogramKDEPainter(
            data,
            bins,
            bandwidth,
            BiocentralPlotAxes.fromTheme(context, xTitle: 'Value', yTitle: 'Frequency'),
            context.bioColors.plotSeries,
          ),
        );
      },
    );
  }
}

class _HistogramKDEPainter extends CustomPainter {
  final List<double> data;
  final int bins;
  final double bandwidth;
  final BiocentralPlotAxes axes;

  TextStyle get plotTextStyle => axes.tickStyle;
  Color get axisColor => axes.axisColor;

  /// [0] histogram, [1] KDE, [3] mean / std dev
  final List<Color> seriesColors;

  Color get colorHistogram => seriesColors[0];
  Color get colorKDE => seriesColors[1 % seriesColors.length];
  Color get colorMean => seriesColors[3 % seriesColors.length];
  Color get colorNormalDist => axisColor;

  _HistogramKDEPainter(this.data, this.bins, this.bandwidth, this.axes, this.seriesColors);

  @override
  void paint(Canvas canvas, Size size) {
    // Calculate metrics
    final double minValue = data.reduce(math.min);
    final double maxValue = data.reduce(math.max);
    final double mean = data.reduce((a, b) => a + b) / data.length;
    final double variance = data.map((x) => math.pow(x - mean, 2)).reduce((a, b) => a + b) / (data.length - 1);
    final double stdDev = math.sqrt(variance);

    // Compute histogram
    final double range = maxValue - minValue;
    final double binWidth = range / bins;
    final List<int> histogram = List<int>.filled(bins, 0);
    for (final value in data) {
      final int binIndex = ((value - minValue) / binWidth).floor();
      if (binIndex >= 0 && binIndex < bins) {
        histogram[binIndex]++;
      }
    }
    final int maxCount = histogram.reduce(math.max);

    // Axes: counts on y, values on x; room above the plot for the "Mean" label
    final yScale = BiocentralAxisScale.nice(0, maxCount.toDouble(), includeZero: true, integerSteps: true);
    final xScale = BiocentralAxisScale.nice(minValue, maxValue);
    final Rect plot = axes.plotRect(size, yScale, top: axes.tickLabelHeight + BiocentralPlotAxes.gap);
    double toX(double value) => plot.left + xScale.normalize(value) * plot.width;
    double toY(double count) => plot.bottom - yScale.normalize(count) * plot.height;

    // Compute KDE
    final List<_Point> kdePoints = [];
    for (int i = 0; i <= 100; i++) {
      final double x = minValue + (i / 100) * range;
      double y = 0;
      for (final value in data) {
        y += math.exp(-math.pow(x - value, 2) / (2 * bandwidth * bandwidth));
      }
      y /= data.length * bandwidth * math.sqrt(2 * math.pi);
      kdePoints.add(_Point(x, y));
    }

    // Normalize KDE: peak at the height of the highest bar
    final double maxKDE = kdePoints.map((p) => p.y).reduce(math.max);
    final List<_Point> normalizedKDE = kdePoints.map((p) => _Point(p.x, p.y / maxKDE * maxCount)).toList();

    // Draw histogram
    final Paint histogramPaint = Paint()
      ..color = colorHistogram
      ..style = PaintingStyle.fill;

    for (int i = 0; i < bins; i++) {
      final Rect rect = Rect.fromLTRB(
        toX(minValue + i * binWidth),
        toY(histogram[i].toDouble()),
        toX(minValue + (i + 1) * binWidth),
        plot.bottom,
      );
      canvas.drawRect(rect, histogramPaint);
    }

    // Draw KDE
    final Paint kdePaint = Paint()
      ..color = colorKDE
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final Path kdePath = Path();
    for (int i = 0; i < normalizedKDE.length; i++) {
      final _Point point = normalizedKDE[i];
      final double x = toX(point.x);
      final double y = toY(point.y);
      if (i == 0) {
        kdePath.moveTo(x, y);
      } else {
        kdePath.lineTo(x, y);
      }
    }
    canvas.drawPath(kdePath, kdePaint);

    // Draw normal distribution as a reference
    drawNormalDistribution(canvas, toX, toY, minValue, maxValue, mean, stdDev, variance, maxCount);

    // Highlight Mean and Standard Deviation
    highlightMeanAndStdDev(canvas, plot, toX, mean, stdDev);

    // Draw legend
    drawLegend(canvas, size);

    // Draw axes, ticks and titles
    axes.drawAxisLines(canvas, plot);
    axes.drawXTicks(canvas, plot, xScale);
    axes.drawYTicks(canvas, plot, yScale);
    axes.drawTitles(canvas, size, plot);
  }

  void drawNormalDistribution(
    Canvas canvas,
    double Function(double) toX,
    double Function(double) toY,
    double minValue,
    double maxValue,
    double mean,
    double stdDev,
    double variance,
    int maxCount,
  ) {
    // Create normal distribution points
    final List<_Point> normalPoints = [];
    for (int i = 0; i <= 100; i++) {
      final double x = minValue + (i / 100) * (maxValue - minValue);
      final double y = (1 / (stdDev * math.sqrt(2 * math.pi))) * math.exp(-math.pow(x - mean, 2) / (2 * variance));
      normalPoints.add(_Point(x, y));
    }

    // Normalize the points: peak at the height of the highest bar
    final double maxY = normalPoints.map((p) => p.y).reduce(math.max);
    final List<_Point> normalizedPoints = normalPoints.map((p) => _Point(p.x, p.y / maxY * maxCount)).toList();

    // Draw the normal distribution curve
    final Paint normalPaint = Paint()
      ..color = colorNormalDist
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final Path normalPath = Path();
    for (int i = 0; i < normalizedPoints.length; i++) {
      final _Point point = normalizedPoints[i];
      final double x = toX(point.x);
      final double y = toY(point.y);
      if (i == 0) {
        normalPath.moveTo(x, y);
      } else {
        normalPath.lineTo(x, y);
      }
    }
    canvas.drawPath(normalPath, normalPaint);
  }

  void highlightMeanAndStdDev(
    Canvas canvas,
    Rect plot,
    double Function(double) toX,
    double mean,
    double stdDev,
  ) {
    final Paint meanPaint = Paint()
      ..color = colorMean
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final double meanX = toX(mean);

    // Draw mean line
    canvas.drawLine(Offset(meanX, plot.top), Offset(meanX, plot.bottom), meanPaint);

    // Draw standard deviation range
    final double leftStdDevX = toX(mean - stdDev);
    final double rightStdDevX = toX(mean + stdDev);

    canvas.drawLine(Offset(leftStdDevX, plot.bottom), Offset(rightStdDevX, plot.bottom), meanPaint);

    // Add labels
    final TextPainter meanPainter = TextPainter(
      text: TextSpan(text: 'Mean', style: plotTextStyle.copyWith(color: colorMean)),
      textDirection: TextDirection.ltr,
    );
    meanPainter.layout();
    meanPainter.paint(canvas, Offset(meanX - meanPainter.width / 2, plot.top - meanPainter.height - BiocentralPlotAxes.gap / 2));

    final TextPainter stdDevPainter = TextPainter(
      text: TextSpan(text: '±1 StdDev', style: plotTextStyle.copyWith(color: colorMean)),
      textDirection: TextDirection.ltr,
    );
    stdDevPainter.layout();
    stdDevPainter.paint(
      canvas,
      Offset((leftStdDevX + rightStdDevX) / 2 - stdDevPainter.width / 2, plot.bottom - stdDevPainter.height - 2),
    );
  }

  void drawLegend(Canvas canvas, Size size) {
    final double legendX = size.width - 100;
    final double legendY = 20;
    final double itemHeight = 20;

    // KDE legend item
    canvas.drawLine(
      Offset(legendX, legendY),
      Offset(legendX + 30, legendY),
      Paint()
        ..color = colorKDE
        ..strokeWidth = 2,
    );
    final kdePainter = TextPainter(
      text: TextSpan(text: 'Distribution (KDE) of your data', style: plotTextStyle),
      textDirection: TextDirection.ltr,
    );
    kdePainter.layout();
    kdePainter.paint(canvas, Offset(legendX + 35, legendY - 6));

    // Normal distribution legend item
    canvas.drawLine(
      Offset(legendX, legendY + itemHeight),
      Offset(legendX + 30, legendY + itemHeight),
      Paint()
        ..color = colorNormalDist
        ..strokeWidth = 2,
    );
    final normalPainter = TextPainter(
      text: TextSpan(text: 'Theoretical Normal Distribution', style: plotTextStyle),
      textDirection: TextDirection.ltr,
    );
    normalPainter.layout();
    normalPainter.paint(canvas, Offset(legendX + 35, legendY + itemHeight - 6));
  }

  @override
  // Repaint only when the theme changes (e.g. light/dark toggle)
  bool shouldRepaint(covariant _HistogramKDEPainter oldDelegate) => oldDelegate.axisColor != axisColor;
}

class _Point {
  final double x;
  final double y;

  _Point(this.x, this.y);
}
