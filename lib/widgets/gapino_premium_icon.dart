import 'package:flutter/material.dart';

/// Gapino's own lightweight line-icon family. Kept vector-based for crisp
/// rendering at every Android density and low GPU cost.
class GapinoPremiumIcon extends StatelessWidget {
  const GapinoPremiumIcon({
    super.key,
    required this.kind,
    this.selected = false,
    this.size = 27,
  });

  final String kind;
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: selected ? 1.10 : 1.0,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutBack,
      child: CustomPaint(
        size: Size.square(size),
        painter: _GapinoIconPainter(
          kind: kind,
          color: selected ? const Color(0xFFFFD978) : const Color(0xFFB9A98B),
          selected: selected,
        ),
      ),
    );
  }
}

class _GapinoIconPainter extends CustomPainter {
  const _GapinoIconPainter({
    required this.kind,
    required this.color,
    required this.selected,
  });

  final String kind;
  final Color color;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 28;
    canvas.save();
    canvas.scale(scale);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color.withValues(alpha: selected ? 0.18 : 0.08);

    if (selected) {
      canvas.drawCircle(const Offset(14, 14), 12.2, fill);
      canvas.drawCircle(const Offset(14, 14), 12.2, p..color = color.withValues(alpha: 0.55));
      p.color = color;
    }

    switch (kind) {
      case 'home':
        final roof = Path()..moveTo(3.5, 13)..lineTo(14, 4)..lineTo(24.5, 13);
        canvas.drawPath(roof, p);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(6.5, 12, 21.5, 24), const Radius.circular(2)), p);
        canvas.drawLine(const Offset(12, 24), const Offset(12, 16), p);
        canvas.drawLine(const Offset(16, 24), const Offset(16, 16), p);
        break;
      case 'games':
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(3, 8, 25, 21), const Radius.circular(5)), p);
        canvas.drawLine(const Offset(8, 14.5), const Offset(14, 14.5), p);
        canvas.drawLine(const Offset(11, 11.5), const Offset(11, 17.5), p);
        canvas.drawCircle(const Offset(19, 13), 1.1, Paint()..color = color);
        canvas.drawCircle(const Offset(22, 16.5), 1.1, Paint()..color = color);
        break;
      case 'gold':
        final shield = Path()..moveTo(14, 3)..lineTo(23, 7)..lineTo(22, 17)..quadraticBezierTo(20, 22, 14, 25)..quadraticBezierTo(8, 22, 6, 17)..lineTo(5, 7)..close();
        canvas.drawPath(shield, p);
        canvas.drawPath(Path()..moveTo(14, 7)..lineTo(16, 12)..lineTo(21, 12)..lineTo(17, 15)..lineTo(18.5, 20)..lineTo(14, 17)..lineTo(9.5, 20)..lineTo(11, 15)..lineTo(7, 12)..lineTo(12, 12)..close(), p);
        break;
      case 'profile':
        canvas.drawCircle(const Offset(14, 9), 4.2, p);
        canvas.drawPath(Path()..moveTo(5, 24)..quadraticBezierTo(5.5, 16.5, 14, 16.5)..quadraticBezierTo(22.5, 16.5, 23, 24), p);
        break;
      case 'settings':
        canvas.drawCircle(const Offset(14, 14), 8.5, p);
        canvas.drawCircle(const Offset(14, 14), 3.1, p);
        for (var i = 0; i < 8; i++) {
          final a = i * 3.141592653589793 / 4;
          final x1 = 14 + 9.5 * (i == 0 || i == 4 ? 1 : (i == 2 || i == 6 ? 0 : 0.70710678)) * (i == 4 || i == 5 || i == 6 ? -1 : 1);
          final y1 = 14 + 9.5 * (i == 2 || i == 6 ? 1 : (i == 0 || i == 4 ? 0 : 0.70710678)) * (i >= 2 && i <= 6 ? (i == 4 ? 0 : 1) : -1);
          canvas.drawLine(Offset(14 + 8.5 * _cos(a), 14 + 8.5 * _sin(a)), Offset(14 + 11 * _cos(a), 14 + 11 * _sin(a)), p);
        }
        break;
      case 'themes':
        canvas.drawCircle(const Offset(14, 14), 10, p);
        canvas.drawArc(const Rect.fromCircle(center: const Offset(14, 14), radius: 10), -1.5708, 3.14159, false, p..style = PaintingStyle.fill);
        p.style = PaintingStyle.stroke;
        canvas.drawCircle(const Offset(10, 10), 1.1, Paint()..color = color);
        canvas.drawCircle(const Offset(18, 10), 1.1, Paint()..color = color);
        canvas.drawCircle(const Offset(10, 18), 1.1, Paint()..color = color);
        break;
      default:
        canvas.drawCircle(const Offset(14, 14), 9, p);
    }
    canvas.restore();
  }

  double _cos(double value) => _trig(value, true);
  double _sin(double value) => _trig(value, false);
  double _trig(double value, bool cosine) => cosine ? _cosValue(value) : _sinValue(value);
  double _cosValue(double value) => value == 0 ? 1 : value == 3.141592653589793 ? -1 : _sinApprox(value + 1.5707963267948966);
  double _sinValue(double value) => _sinApprox(value);
  double _sinApprox(double value) {
    while (value > 3.141592653589793) { value -= 6.283185307179586; }
    while (value < -3.141592653589793) { value += 6.283185307179586; }
    final x = value;
    return 1.2732395447351628 * x - 0.4052847345693511 * x * x.abs();
  }

  @override
  bool shouldRepaint(covariant _GapinoIconPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.color != color || oldDelegate.selected != selected;
}
