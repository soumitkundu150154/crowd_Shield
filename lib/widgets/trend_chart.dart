import 'package:flutter/material.dart';
import '../services/dashboard_socket.dart';
import '../theme/app_theme.dart';

/// Rolling line chart of crowd count + risk score over the last N
/// processed frames for a camera. Built with CustomPainter (no external
/// charting package) and styled to match the dark ops-center theme.
class TrendChart extends StatelessWidget {
  final List<TrendPoint> points;
  const TrendChart({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) {
      return Container(
        height: 120,
        width: double.infinity,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: CS.bgSurface.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: CS.border),
        ),
        child: const Text('Collecting trend data…',
            style: TextStyle(color: CS.textMuted, fontSize: 12)),
      );
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: CS.bgSurface.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CS.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 110,
            width: double.infinity,
            child: CustomPaint(painter: _TrendPainter(points: points)),
          ),
          const SizedBox(height: 10),
          const Row(
            children: [
              _LegendDot(color: CS.accent, label: 'Crowd count'),
              SizedBox(width: 16),
              _LegendDot(color: CS.riskHigh, label: 'Risk score'),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            boxShadow: [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 6)],
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 11, color: CS.textSecondary)),
      ],
    );
  }
}

class _TrendPainter extends CustomPainter {
  final List<TrendPoint> points;
  _TrendPainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    final maxCount = points.map((p) => p.count).fold<double>(0, (a, b) => b > a ? b : a);
    // Headroom above the tallest point so the count line never clips the top edge.
    final countScale = maxCount > 0 ? size.height / (maxCount * 1.2) : 1.0;
    final riskScale = size.height / 100.0; // risk score is always 0-100

    final gridPaint = Paint()
      ..color = CS.border.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (int i = 1; i < 3; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final dx = size.width / (points.length - 1);
    final countPath = Path();
    final riskPath = Path();

    for (int i = 0; i < points.length; i++) {
      final x = dx * i;
      final countY = (size.height - (points[i].count * countScale)).clamp(0.0, size.height);
      final riskY = (size.height - (points[i].riskScore * riskScale)).clamp(0.0, size.height);
      if (i == 0) {
        countPath.moveTo(x, countY);
        riskPath.moveTo(x, riskY);
      } else {
        countPath.lineTo(x, countY);
        riskPath.lineTo(x, riskY);
      }
    }

    // Soft glow under the risk line to match the rest of the UI's glow accents.
    final glowPaint = Paint()
      ..color = CS.riskHigh.withValues(alpha: 0.18)
      ..strokeWidth = 6
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawPath(riskPath, glowPaint);

    final countPaint = Paint()
      ..color = CS.accent
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    final riskPaint = Paint()
      ..color = CS.riskHigh
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(countPath, countPaint);
    canvas.drawPath(riskPath, riskPaint);
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) {
    if (oldDelegate.points.length != points.length) return true;
    if (points.isEmpty) return false;
    final oldLast = oldDelegate.points.last;
    final newLast = points.last;
    return oldLast.count != newLast.count || oldLast.riskScore != newLast.riskScore;
  }
}
