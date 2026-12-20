import 'dart:math' as math;

import 'package:flutter/material.dart';

/// NA Connect: the slogan shown with the logo, "ابن الوطن" and the flag of Algeria.
/// The flag is drawn here because Windows shows the flag emoji as the two letters "DZ".
const String kNaSlogan = 'ابن الوطن';

class NaSlogan extends StatelessWidget {
  final Color? color;
  final double fontSize;

  const NaSlogan({super.key, this.color, this.fontSize = 13});

  @override
  Widget build(BuildContext context) {
    final textColor = color ?? Theme.of(context).textTheme.titleMedium?.color;
    // Right to left, so the flag comes after the words, as in "ابن الوطن 🇩🇿".
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            kNaSlogan,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
          SizedBox(width: fontSize * 0.45),
          AlgeriaFlag(height: fontSize + 1),
        ],
      ),
    );
  }
}

/// The flag of Algeria: green and white halves with a red crescent and star.
class AlgeriaFlag extends StatelessWidget {
  final double height;

  const AlgeriaFlag({super.key, this.height = 14});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: height * 1.5,
      height: height,
      child: CustomPaint(painter: _AlgeriaFlagPainter()),
    );
  }
}

class _AlgeriaFlagPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
        Rect.fromLTWH(0, 0, w / 2, h), Paint()..color = const Color(0xFF006233));
    canvas.drawRect(
        Rect.fromLTWH(w / 2, 0, w - w / 2, h), Paint()..color = Colors.white);

    final red = Paint()
      ..color = const Color(0xFFD21034)
      ..isAntiAlias = true;
    final center = Offset(w / 2, h / 2);
    final crescent = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: center, radius: 0.25 * h)),
      Path()
        ..addOval(Rect.fromCircle(
            center: center.translate(0.0625 * h, 0), radius: 0.2 * h)),
    );
    canvas.drawPath(crescent, red);

    // Five-pointed star inside the crescent, one point towards the crescent.
    final starCenter = center.translate(0.075 * h, 0);
    final outer = 0.125 * h;
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final angle = math.pi + i * math.pi / 5;
      final radius = i.isEven ? outer : outer * 0.382;
      final x = starCenter.dx + radius * math.cos(angle);
      final y = starCenter.dy + radius * math.sin(angle);
      if (i == 0) {
        star.moveTo(x, y);
      } else {
        star.lineTo(x, y);
      }
    }
    star.close();
    canvas.drawPath(star, red);

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..color = const Color(0x40000000),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
