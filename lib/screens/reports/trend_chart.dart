import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';

class TrendChart extends StatelessWidget {
  final List<TrendBucket> buckets;
  const TrendChart({super.key, required this.buckets});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.infinite,
        painter: _TrendPainter(buckets, context.c),
      );
}

class _TrendPainter extends CustomPainter {
  final List<TrendBucket> buckets;
  final AppColors c;
  _TrendPainter(this.buckets, this.c);

  void _text(Canvas canvas, String t, double cx, double y, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(cx - tp.width / 2, y));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final maxV = buckets.fold<double>(0, (a, b) => max(a, b.value));
    if (buckets.isEmpty || maxV <= 0) {
      _text(canvas, 'No sales in this period', size.width / 2,
          size.height / 2 - 10, sans(15, color: c.muted));
      return;
    }

    const topPad = 24.0;
    const bottomPad = 24.0;
    final chartH = size.height - topPad - bottomPad;
    final baseY = topPad + chartH;
    final slot = size.width / buckets.length;
    final barW = max(4.0, slot * (buckets.length > 16 ? .6 : .46));

    final grid = Paint()
      ..color = c.border
      ..strokeWidth = 1;
    for (var g = 1; g <= 3; g++) {
      final y = baseY - chartH * g / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    canvas.drawLine(Offset(0, baseY), Offset(size.width, baseY),
        Paint()
          ..color = c.border
          ..strokeWidth = 1.5);

    final labelStyle = sans(11.5, w: FontWeight.w600, color: c.muted);
    for (var i = 0; i < buckets.length; i++) {
      final b = buckets[i];
      final cx = slot * i + slot / 2;
      final h = b.value / maxV * chartH;
      if (b.value > 0) {
        final isMax = b.value == maxV;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(cx - barW / 2, baseY - max(h, 3), barW, max(h, 3)),
            const Radius.circular(5),
          ),
          Paint()..color = isMax ? c.accent : tint(c.accent, .32),
        );
        if (isMax) {
          _text(canvas, moneyShort(b.value), cx, baseY - h - 22,
              mono(12, w: FontWeight.w800, color: c.text));
        }
      }
      if (b.label.isNotEmpty) {
        _text(canvas, b.label, cx, baseY + 6, labelStyle);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) =>
      old.buckets != buckets || old.c != c;
}
