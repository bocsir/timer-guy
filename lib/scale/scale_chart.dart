// A small live line chart for the hanging scale's readings. No chart package:
// a CustomPainter keeps the app's dependency list short and the drawing is
// three lines and a path.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:forui/forui.dart';
import 'package:timer_guy/scale/scale_reading.dart';
import 'package:timer_guy/theme/theme.dart';

class ScaleChart extends StatelessWidget {
  const ScaleChart({
    super.key,
    required this.samples,
    required this.averageKg,
    this.placeholder = 'Waiting for readings',
    this.height = 240,
  });

  final List<ScaleSample> samples;
  final double? averageKg;
  final String placeholder;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;

    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _ScaleChartPainter(
          samples: samples,
          averageKg: averageKg,
          placeholder: placeholder,
          lineColor: colors.accent,
          gridColor: colors.border.withValues(alpha: 0.55),
          labelColor: colors.mutedForeground,
          fillColor: colors.accent.withValues(alpha: 0.18),
        ),
      ),
    );
  }
}

class _ScaleChartPainter extends CustomPainter {
  _ScaleChartPainter({
    required this.samples,
    required this.averageKg,
    required this.placeholder,
    required this.lineColor,
    required this.gridColor,
    required this.labelColor,
    required this.fillColor,
  });

  final List<ScaleSample> samples;
  final double? averageKg;
  final String placeholder;
  final Color lineColor;
  final Color gridColor;
  final Color labelColor;
  final Color fillColor;

  static const Duration _window = Duration(seconds: 30);
  static const Duration _minWindow = Duration(seconds: 5);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 80 || size.height <= 60) return;

    final plot = Rect.fromLTRB(46, 10, size.width - 10, size.height - 26);
    final span = samples.isEmpty ? Duration.zero : samples.last.at;
    final window = span < _window
        ? (span < _minWindow ? _minWindow : span)
        : _window;
    final start = span > window ? span - window : Duration.zero;
    final visible = samples.where((sample) => sample.at >= start).toList();

    var lo = double.infinity;
    var hi = double.negativeInfinity;
    for (final sample in visible) {
      lo = math.min(lo, sample.kg);
      hi = math.max(hi, sample.kg);
    }
    if (averageKg != null) {
      lo = math.min(lo, averageKg!);
      hi = math.max(hi, averageKg!);
    }
    if (!lo.isFinite || !hi.isFinite) {
      lo = 0;
      hi = 1;
    }
    if (hi - lo < 1) {
      final middle = (hi + lo) / 2;
      lo = middle - 0.5;
      hi = middle + 0.5;
    } else {
      final pad = (hi - lo) * 0.08;
      lo -= pad;
      hi += pad;
    }

    _drawGrid(canvas, size, plot, lo, hi, start, window);

    if (visible.isEmpty) {
      _label(canvas, placeholder, plot.center, color: labelColor, fontSize: 14);
      return;
    }

    double xOf(ScaleSample sample) {
      final progress =
          (sample.at - start).inMicroseconds / window.inMicroseconds;
      return plot.left + progress.clamp(0.0, 1.0) * plot.width;
    }

    double yOf(double kg) {
      final progress = (kg - lo) / (hi - lo);
      return plot.bottom - progress.clamp(0.0, 1.0) * plot.height;
    }

    final line = Path();
    final fill = Path();
    for (var i = 0; i < visible.length; i++) {
      final point = Offset(xOf(visible[i]), yOf(visible[i].kg));
      if (i == 0) {
        line.moveTo(point.dx, point.dy);
        fill
          ..moveTo(point.dx, plot.bottom)
          ..lineTo(point.dx, point.dy);
      } else {
        line.lineTo(point.dx, point.dy);
        fill.lineTo(point.dx, point.dy);
      }
    }
    final last = Offset(xOf(visible.last), yOf(visible.last.kg));
    fill
      ..lineTo(last.dx, plot.bottom)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [fillColor, fillColor.withValues(alpha: 0)],
        ).createShader(plot),
    );

    canvas.drawPath(
      line,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    final average = averageKg;
    if (average != null) {
      final y = yOf(average);
      _drawDashedLine(canvas, plot, y);
      _label(
        canvas,
        'avg ${average.toStringAsFixed(2)}',
        Offset(plot.right - 4, y - 8),
        color: lineColor.withValues(alpha: 0.85),
        fontSize: 11,
        align: TextAlign.right,
      );
    }

    canvas.drawCircle(last, 5, Paint()..color = lineColor);
    canvas.drawCircle(
      last,
      5,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _drawGrid(
    Canvas canvas,
    Size size,
    Rect plot,
    double lo,
    double hi,
    Duration start,
    Duration window,
  ) {
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    for (var i = 0; i <= 4; i++) {
      final t = i / 4;
      final y = plot.top + plot.height * t;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);

      final value = hi - (hi - lo) * t;
      _label(
        canvas,
        value.toStringAsFixed(1),
        Offset(plot.left - 8, y),
        color: labelColor,
        fontSize: 11,
        align: TextAlign.right,
        centerVertically: true,
      );
    }

    final labels = [
      _seconds(start),
      _seconds(start + window ~/ 2),
      _seconds(start + window),
    ];
    for (var i = 0; i < labels.length; i++) {
      final x = plot.left + plot.width * (i / (labels.length - 1));
      _label(
        canvas,
        labels[i],
        Offset(x, plot.bottom + 6),
        color: labelColor,
        fontSize: 10,
        align: i == 0
            ? TextAlign.left
            : i == labels.length - 1
            ? TextAlign.right
            : TextAlign.center,
      );
    }

    final border = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    canvas.drawLine(plot.bottomLeft, plot.bottomRight, border);
  }

  void _drawDashedLine(Canvas canvas, Rect plot, double y) {
    final paint = Paint()
      ..color = lineColor.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    const dash = 5.0;
    const gap = 4.0;
    var x = plot.left;
    while (x < plot.right) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + dash, plot.right), y),
        paint,
      );
      x += dash + gap;
    }
  }

  void _label(
    Canvas canvas,
    String text,
    Offset at, {
    required Color color,
    required double fontSize,
    TextAlign align = TextAlign.left,
    bool centerVertically = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontFamily: 'IBMPlexMono',
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: align,
    )..layout();

    final dx = switch (align) {
      TextAlign.right => at.dx - painter.width,
      TextAlign.center => at.dx - painter.width / 2,
      _ => at.dx,
    };
    final dy = centerVertically ? at.dy - painter.height / 2 : at.dy;
    painter.paint(canvas, Offset(dx, dy));
  }

  String _seconds(Duration duration) {
    final seconds = duration.inMilliseconds / 1000;
    if (seconds >= 60) {
      final minutes = seconds ~/ 60;
      final rest = (seconds % 60).round();
      return '$minutes:${rest.toString().padLeft(2, '0')}';
    }
    return '${seconds.toStringAsFixed(seconds < 10 ? 1 : 0)}s';
  }

  @override
  bool shouldRepaint(_ScaleChartPainter oldDelegate) =>
      oldDelegate.samples.length != samples.length ||
      oldDelegate.averageKg != averageKg ||
      oldDelegate.placeholder != placeholder ||
      oldDelegate.lineColor != lineColor;
}
