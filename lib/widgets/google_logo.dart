import 'package:flutter/material.dart';

/// Official four-color Google G (Sign in with Google).
class GoogleLogo extends StatelessWidget {
  const GoogleLogo({super.key, this.size = 24, this.boxed = false});

  final double size;
  final bool boxed;

  @override
  Widget build(BuildContext context) {
    final mark = SizedBox(
      width: size,
      height: size,
      child: const CustomPaint(painter: _GoogleGPainter()),
    );
    if (!boxed) return mark;
    return Container(
      width: size + 8,
      height: size + 8,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
      ),
      child: mark,
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  const _GoogleGPainter();

  static const _blue = Color(0xFF4285F4);
  static const _green = Color(0xFF34A853);
  static const _yellow = Color(0xFFFBBC05);
  static const _red = Color(0xFFEA4335);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()..style = PaintingStyle.fill;

    paint.color = _blue;
    canvas.drawPath(_bluePath(), paint);
    paint.color = _green;
    canvas.drawPath(_greenPath(), paint);
    paint.color = _yellow;
    canvas.drawPath(_yellowPath(), paint);
    paint.color = _red;
    canvas.drawPath(_redPath(), paint);
  }

  Path _bluePath() {
    final path = Path()..moveTo(22.56, 12.25);
    path.cubicTo(22.56, 11.47, 22.49, 10.72, 22.36, 10);
    path.lineTo(12, 10);
    path.lineTo(12, 14.26);
    path.lineTo(17.92, 14.26);
    path.cubicTo(17.66, 15.63, 16.88, 16.79, 15.71, 17.57);
    path.lineTo(15.71, 20.34);
    path.lineTo(19.28, 20.34);
    path.cubicTo(21.36, 18.42, 22.56, 15.6, 22.56, 12.25);
    path.close();
    return path;
  }

  Path _greenPath() {
    final path = Path()..moveTo(12, 23);
    path.cubicTo(14.97, 23, 17.46, 22.02, 19.28, 20.34);
    path.lineTo(15.71, 17.57);
    path.cubicTo(14.73, 18.23, 13.48, 18.63, 12, 18.63);
    path.cubicTo(9.14, 18.63, 6.71, 16.7, 5.84, 14.1);
    path.lineTo(2.18, 14.1);
    path.lineTo(2.18, 16.94);
    path.cubicTo(3.99, 20.53, 7.7, 23, 12, 23);
    path.close();
    return path;
  }

  Path _yellowPath() {
    final path = Path()..moveTo(5.84, 14.09);
    path.cubicTo(5.62, 13.43, 5.49, 12.73, 5.49, 12);
    path.cubicTo(5.49, 11.27, 5.62, 10.57, 5.84, 9.91);
    path.lineTo(5.84, 7.07);
    path.lineTo(2.18, 7.07);
    path.cubicTo(1.43, 8.55, 1, 10.22, 1, 12);
    path.cubicTo(1, 13.78, 1.43, 15.45, 2.18, 16.93);
    path.lineTo(5.03, 14.71);
    path.lineTo(5.84, 14.09);
    path.close();
    return path;
  }

  Path _redPath() {
    final path = Path()..moveTo(12, 5.38);
    path.cubicTo(13.62, 5.38, 15.06, 5.94, 16.21, 7.02);
    path.lineTo(19.36, 3.87);
    path.cubicTo(17.45, 2.09, 14.97, 1, 12, 1);
    path.cubicTo(7.7, 1, 3.99, 3.47, 2.18, 7.07);
    path.lineTo(5.84, 9.91);
    path.cubicTo(6.71, 7.31, 9.14, 5.38, 12, 5.38);
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
