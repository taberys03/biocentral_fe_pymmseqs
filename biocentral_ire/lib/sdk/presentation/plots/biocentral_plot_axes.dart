import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:biocentral/sdk/presentation/style/biocentral_spacing.dart';

/// Axis value range with "nice" tick steps (1, 2, 2.5 or 5 × 10ⁿ) and at most [maxTicks] ticks,
/// independent of the number of data points
class BiocentralAxisScale {
  final double min;
  final double max;
  final double step;

  const BiocentralAxisScale._(this.min, this.max, this.step);

  /// [includeZero]: for bars and counts, so the axis starts at 0.
  /// [integerSteps]: for discrete values (e.g. epochs), so no tick lies between two values
  factory BiocentralAxisScale.nice(
    double dataMin,
    double dataMax, {
    bool includeZero = false,
    bool integerSteps = false,
    int maxTicks = 6,
  }) {
    double lo = includeZero ? math.min(0, dataMin) : dataMin;
    double hi = includeZero ? math.max(0, dataMax) : dataMax;
    if (!lo.isFinite || !hi.isFinite) {
      lo = 0;
      hi = 1;
    }
    if (hi == lo) {
      if (lo == 0) {
        hi = 1;
      } else {
        final pad = lo.abs() * 0.1;
        lo = includeZero && lo >= 0 ? 0 : lo - pad;
        hi += pad;
      }
    }

    const double epsilon = 1e-9;
    double magnitude = math.pow(10, (math.log((hi - lo) / maxTicks) / math.ln10).floor()).toDouble();
    while (true) {
      for (final factor in const [1.0, 2.0, 2.5, 5.0]) {
        final step = factor * magnitude;
        if (integerSteps && (step < 1 || step != step.roundToDouble())) {
          continue;
        }
        final niceMin = (lo / step + epsilon).floor() * step;
        final niceMax = (hi / step - epsilon).ceil() * step;
        if (((niceMax - niceMin) / step).round() + 1 <= maxTicks) {
          return BiocentralAxisScale._(niceMin, niceMax, step);
        }
      }
      magnitude *= 10;
    }
  }

  List<double> get ticks {
    final count = ((max - min) / step).round() + 1;
    return List.generate(count, (i) => min + i * step);
  }

  /// Position of [value] between 0 (axis start) and 1 (axis end)
  double normalize(double value) => (value - min) / (max - min);

  /// Only as many decimals as the step needs
  int get decimals {
    for (int d = 0; d <= 6; d++) {
      final scaled = step * math.pow(10, d);
      if ((scaled - scaled.round()).abs() < 1e-6) {
        return d;
      }
    }
    return 6;
  }

  String format(double value) => formatAxisNumber(value, decimals);
}

/// Formats [value] with [decimals] decimals and thousands separators ("9,082", "0.25")
String formatAxisNumber(double value, int decimals) {
  final String fixed = value.abs().toStringAsFixed(decimals);
  final parts = fixed.split('.');
  final String integerPart = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  final bool negative = value < 0 && double.parse(fixed) != 0;
  return '${negative ? '-' : ''}$integerPart${parts.length > 1 ? '.${parts[1]}' : ''}';
}

/// Shared axis layout of the hand-drawn plots: the plot area leaves room for the widest y tick label and the
/// axis titles, so labels never overlap. Titles are centred on their axis (x below, y beside it)
class BiocentralPlotAxes {
  static const double tickLength = 5;
  static const double gap = BiocentralSpacing.xs;

  final String xTitle;
  final String yTitle;
  final TextStyle tickStyle;
  final TextStyle titleStyle;
  final Color axisColor;

  const BiocentralPlotAxes({
    required this.xTitle,
    required this.yTitle,
    required this.tickStyle,
    required this.titleStyle,
    required this.axisColor,
  });

  /// Tick labels in onSurfaceVariant, titles in onSurface
  factory BiocentralPlotAxes.fromTheme(BuildContext context, {String xTitle = '', String yTitle = ''}) {
    final theme = Theme.of(context);
    final TextStyle base = theme.textTheme.labelMedium ?? const TextStyle();
    return BiocentralPlotAxes(
      xTitle: xTitle,
      yTitle: yTitle,
      tickStyle: base.copyWith(color: theme.colorScheme.onSurfaceVariant),
      titleStyle: (theme.textTheme.labelLarge ?? base).copyWith(color: theme.colorScheme.onSurface),
      axisColor: theme.colorScheme.onSurface,
    );
  }

  static TextPainter layoutText(String text, TextStyle style) {
    return TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
  }

  double get tickLabelHeight => layoutText('0', tickStyle).height;

  /// Plot area within [size]. [top] and [right] leave room for things drawn above or right of the data
  Rect plotRect(Size size, BiocentralAxisScale yScale, {double top = BiocentralSpacing.s, double right = BiocentralSpacing.s}) {
    final double yTickWidth = yScale.ticks.map((tick) => layoutText(yScale.format(tick), tickStyle).width).fold(0.0, math.max);
    final double yTitleSpace = yTitle.isEmpty ? 0 : layoutText(yTitle, titleStyle).height + gap;
    final double left = yTitleSpace + yTickWidth + gap + tickLength;

    final double xTitleSpace = xTitle.isEmpty ? 0 : layoutText(xTitle, titleStyle).height + gap;
    final double bottom = tickLength + gap + tickLabelHeight + xTitleSpace;

    return Rect.fromLTRB(
      left,
      top,
      math.max(left + 1, size.width - right),
      math.max(top + 1, size.height - bottom),
    );
  }

  Paint get axisPaint => Paint()
    ..color = axisColor
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;

  void drawAxisLines(Canvas canvas, Rect plot) {
    canvas.drawLine(plot.bottomLeft, plot.bottomRight, axisPaint);
    canvas.drawLine(plot.topLeft, plot.bottomLeft, axisPaint);
  }

  void drawYTicks(Canvas canvas, Rect plot, BiocentralAxisScale scale) {
    for (final tick in scale.ticks) {
      final double y = plot.bottom - scale.normalize(tick) * plot.height;
      canvas.drawLine(Offset(plot.left - tickLength, y), Offset(plot.left, y), axisPaint);
      final painter = layoutText(scale.format(tick), tickStyle);
      painter.paint(canvas, Offset(plot.left - tickLength - gap - painter.width, y - painter.height / 2));
    }
  }

  void drawXTicks(Canvas canvas, Rect plot, BiocentralAxisScale scale) {
    for (final tick in scale.ticks) {
      final double x = plot.left + scale.normalize(tick) * plot.width;
      drawXLabel(canvas, plot, x, scale.format(tick));
    }
  }

  /// One x tick with its label centred below [x]
  void drawXLabel(Canvas canvas, Rect plot, double x, String label) {
    canvas.drawLine(Offset(x, plot.bottom), Offset(x, plot.bottom + tickLength), axisPaint);
    final painter = layoutText(label, tickStyle);
    painter.paint(canvas, Offset(x - painter.width / 2, plot.bottom + tickLength + gap));
  }

  void drawTitles(Canvas canvas, Size size, Rect plot) {
    if (xTitle.isNotEmpty) {
      final painter = layoutText(xTitle, titleStyle);
      painter.paint(canvas, Offset(plot.center.dx - painter.width / 2, size.height - painter.height));
    }
    if (yTitle.isNotEmpty) {
      final painter = layoutText(yTitle, titleStyle);
      canvas.save();
      canvas.translate(0, plot.center.dy + painter.width / 2);
      canvas.rotate(-math.pi / 2);
      painter.paint(canvas, Offset.zero);
      canvas.restore();
    }
  }

  /// [label] shortened with "…" so it fits [maxWidth]; unchanged if it already fits
  String fitLabel(String label, double maxWidth) {
    if (layoutText(label, tickStyle).width <= maxWidth) {
      return label;
    }
    int lo = 0;
    int hi = label.length;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (layoutText('${label.substring(0, mid)}…', tickStyle).width <= maxWidth) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo == 0 ? '' : '${label.substring(0, lo)}…';
  }
}
