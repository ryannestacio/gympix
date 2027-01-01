import 'package:flutter/material.dart';

/// Ícone vetorial leve do WhatsApp sem dependência da fonte FontAwesome (~400KB).
class WhatsAppIcon extends StatelessWidget {
  const WhatsAppIcon({
    super.key,
    this.size = 18,
    this.color = const Color(0xFF25D366),
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _WhatsAppPainter(color: color),
      ),
    );
  }
}

class _WhatsAppPainter extends CustomPainter {
  const _WhatsAppPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final bubble = Path()
      ..moveTo(3.2, 20.8)
      ..lineTo(4.6, 16.1)
      ..arcToPoint(
        const Offset(19.6, 6.4),
        radius: const Radius.circular(9.0),
        largeArc: true,
        clockwise: true,
      )
      ..arcToPoint(
        const Offset(7.9, 19.4),
        radius: const Radius.circular(9.0),
        largeArc: false,
        clockwise: true,
      )
      ..close();

    canvas.drawPath(bubble, strokePaint);

    final phonePaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final phone = Path()
      ..moveTo(9.4, 8.2)
      ..cubicTo(9.1, 7.6, 8.8, 7.6, 8.5, 7.6)
      ..lineTo(8.0, 7.6)
      ..cubicTo(7.7, 7.6, 7.3, 7.8, 7.1, 8.2)
      ..cubicTo(6.8, 8.6, 6.4, 9.3, 6.4, 10.4)
      ..cubicTo(6.4, 11.5, 7.2, 12.6, 7.4, 12.8)
      ..cubicTo(7.6, 13.1, 9.1, 15.4, 11.5, 16.3)
      ..cubicTo(13.5, 17.1, 13.9, 16.9, 14.4, 16.8)
      ..cubicTo(15.0, 16.7, 15.9, 16.2, 16.1, 15.6)
      ..cubicTo(16.3, 15.0, 16.3, 14.5, 16.2, 14.4)
      ..cubicTo(16.1, 14.3, 15.9, 14.2, 15.5, 14.0)
      ..lineTo(14.1, 13.3)
      ..cubicTo(13.8, 13.2, 13.6, 13.1, 13.4, 13.4)
      ..cubicTo(13.2, 13.7, 12.8, 14.2, 12.6, 14.4)
      ..cubicTo(12.4, 14.6, 12.2, 14.6, 11.9, 14.4)
      ..cubicTo(11.3, 14.1, 10.5, 13.8, 9.8, 13.0)
      ..cubicTo(9.2, 12.4, 8.8, 11.7, 8.7, 11.4)
      ..cubicTo(8.5, 11.1, 8.7, 10.9, 8.8, 10.8)
      ..lineTo(9.2, 10.3)
      ..cubicTo(9.4, 10.1, 9.5, 9.9, 9.6, 9.7)
      ..cubicTo(9.7, 9.5, 9.6, 9.3, 9.6, 9.1)
      ..close();

    canvas.drawPath(phone, phonePaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WhatsAppPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
