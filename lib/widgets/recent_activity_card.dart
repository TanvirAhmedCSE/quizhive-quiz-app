import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/quiz_models.dart';
import 'category_icon_painter.dart';

class RecentActivityCard extends StatelessWidget {
  final QuizCategory category;
  final String scoreText;
  final VoidCallback onTap;
  final bool showPlayIcon;

  // Total questions user chose to take. 0 = not started yet.
  final int takenTotal;

  const RecentActivityCard({
    super.key,
    required this.category,
    required this.scoreText,
    required this.onTap,
    this.showPlayIcon = false,
    this.takenTotal = 0,
  });

  double _percent() {
    final parts = scoreText.split('/');
    if (parts.length != 2) return 0.0;
    final score = double.tryParse(parts[0]) ?? 0;
    final total = double.tryParse(parts[1]) ?? 1;
    if (total == 0) return 0.0;
    return (score / total).clamp(0.0, 1.0);
  }

  Color _arcColor() => CategoryIconPainter.categoryColor(category.colorIndex);

  @override
  Widget build(BuildContext context) {
    final color = _arcColor();
    final pct = _percent();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            // Category icon
            CategoryIconPainter.buildIcon(category, 48),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    takenTotal > 0
                        ? 'Taken Questions: $takenTotal/${category.questions.length}'
                        : '${category.questions.length} Questions',
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ),
            // Circular arc score badge — same color as category
            SizedBox(
              width: 54,
              height: 54,
              child: CustomPaint(
                painter: _ArcPainter(
                  percent: pct,
                  arcColor: color,
                  trackColor: Colors.grey.shade200,
                  strokeWidth: 3.5,
                ),
                child: Center(
                  child: showPlayIcon
                      ? Icon(Icons.play_arrow_rounded, color: color, size: 26)
                      : Text(
                          scoreText,
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  final double percent;
  final Color arcColor;
  final Color trackColor;
  final double strokeWidth;

  const _ArcPainter({
    required this.percent,
    required this.arcColor,
    required this.trackColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    const startAngle = -math.pi / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    if (percent <= 0) return;

    final arcPaint = Paint()
      ..color = arcColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      2 * math.pi * percent,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.percent != percent || old.arcColor != arcColor;
}
