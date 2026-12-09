import 'package:flutter/material.dart';

enum XIconKind {
  home,
  shop,
  search,
  mail,
  profile,
  reply,
  repost,
  heart,
  bookmark,
  key,
  download,
  book,
  play,
}

/// Crisp 24x24 custom-drawn X / Lucide-style vector icons (zero external deps).
class XIcon extends StatelessWidget {
  const XIcon(
    this.kind, {
    super.key,
    this.size = 24,
    this.color = Colors.white,
    this.filled = false,
  });

  final XIconKind kind;
  final double size;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _XIconPainter(kind: kind, color: color, filled: filled),
      ),
    );
  }
}

class _XIconPainter extends CustomPainter {
  const _XIconPainter({
    required this.kind,
    required this.color,
    required this.filled,
  });

  final XIconKind kind;
  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.scale(s, s);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.85
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (kind) {
      case XIconKind.home:
        final p = Path()
          ..moveTo(3, 10.5)
          ..lineTo(12, 3)
          ..lineTo(21, 10.5)
          ..lineTo(21, 20)
          ..quadraticBezierTo(21, 21, 20, 21)
          ..lineTo(14.5, 21)
          ..lineTo(14.5, 14.5)
          ..lineTo(9.5, 14.5)
          ..lineTo(9.5, 21)
          ..lineTo(4, 21)
          ..quadraticBezierTo(3, 21, 3, 20)
          ..close();
        if (filled) {
          canvas.drawPath(p, fill);
        } else {
          final roof = Path()
            ..moveTo(3, 10.5)
            ..lineTo(12, 3)
            ..lineTo(21, 10.5);
          final body = Path()
            ..moveTo(5, 9.5)
            ..lineTo(5, 20)
            ..lineTo(19, 20)
            ..lineTo(19, 9.5);
          canvas.drawPath(roof, stroke);
          canvas.drawPath(body, stroke);
        }
      case XIconKind.shop:
        final bag = Path()
          ..moveTo(6, 2)
          ..lineTo(3, 6)
          ..lineTo(3, 20)
          ..quadraticBezierTo(3, 22, 5, 22)
          ..lineTo(19, 22)
          ..quadraticBezierTo(21, 22, 21, 20)
          ..lineTo(21, 6)
          ..lineTo(18, 2)
          ..close();
        if (filled) {
          canvas.drawPath(bag, fill);
          final cut = Paint()
            ..color = Colors.black
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(const Offset(3, 6), const Offset(21, 6), cut);
          canvas.drawArc(
            const Rect.fromLTWH(8, 6, 8, 8),
            0,
            3.14159,
            false,
            cut,
          );
        } else {
          canvas.drawPath(bag, stroke);
          canvas.drawLine(const Offset(3, 6), const Offset(21, 6), stroke);
          canvas.drawArc(
            const Rect.fromLTWH(8, 6, 8, 8),
            0,
            3.14159,
            false,
            stroke,
          );
        }
      case XIconKind.search:
        canvas.drawCircle(const Offset(11, 11), 7, stroke);
        canvas.drawLine(
          const Offset(16.2, 16.2),
          const Offset(20.5, 20.5),
          stroke,
        );
      case XIconKind.mail:
        final r = RRect.fromRectAndRadius(
          const Rect.fromLTWH(2.5, 4.5, 19, 15),
          const Radius.circular(2.5),
        );
        if (filled) {
          canvas.drawRRect(r, fill);
          final flap = Path()
            ..moveTo(3, 6)
            ..lineTo(12, 12.5)
            ..lineTo(21, 6);
          canvas.drawPath(
            flap,
            Paint()
              ..color = Colors.black
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.8
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round,
          );
        } else {
          canvas.drawRRect(r, stroke);
          final flap = Path()
            ..moveTo(3, 6.5)
            ..lineTo(12, 13)
            ..lineTo(21, 6.5);
          canvas.drawPath(flap, stroke);
        }
      case XIconKind.profile:
        if (filled) {
          canvas.drawCircle(const Offset(12, 8), 4.2, fill);
          final body = Path()
            ..moveTo(4, 21)
            ..quadraticBezierTo(4, 14, 12, 14)
            ..quadraticBezierTo(20, 14, 20, 21)
            ..close();
          canvas.drawPath(body, fill);
        } else {
          canvas.drawCircle(const Offset(12, 8), 4, stroke);
          final body = Path()
            ..moveTo(4.5, 20.5)
            ..quadraticBezierTo(4.5, 14.5, 12, 14.5)
            ..quadraticBezierTo(19.5, 14.5, 19.5, 20.5);
          canvas.drawPath(body, stroke);
        }
      case XIconKind.reply:
        final p = Path()
          ..moveTo(20.5, 11.5)
          ..cubicTo(20.5, 16.2, 16.7, 19.8, 12, 19.8)
          ..cubicTo(10.6, 19.8, 9.3, 19.5, 8.2, 18.9)
          ..lineTo(3.5, 20.5)
          ..lineTo(5.1, 15.8)
          ..cubicTo(4.4, 14.6, 4, 13.1, 4, 11.5)
          ..cubicTo(4, 6.8, 7.6, 3.5, 12, 3.5)
          ..cubicTo(16.7, 3.5, 20.5, 6.8, 20.5, 11.5)
          ..close();
        canvas.drawPath(p, stroke);
      case XIconKind.repost:
        final top = Path()
          ..moveTo(17, 3)
          ..lineTo(21, 7)
          ..lineTo(17, 11);
        final topLine = Path()
          ..moveTo(3, 11)
          ..lineTo(3, 10)
          ..quadraticBezierTo(3, 7, 6, 7)
          ..lineTo(21, 7);
        final bot = Path()
          ..moveTo(7, 21)
          ..lineTo(3, 17)
          ..lineTo(7, 13);
        final botLine = Path()
          ..moveTo(21, 13)
          ..lineTo(21, 14)
          ..quadraticBezierTo(21, 17, 18, 17)
          ..lineTo(3, 17);
        canvas.drawPath(top, stroke);
        canvas.drawPath(topLine, stroke);
        canvas.drawPath(bot, stroke);
        canvas.drawPath(botLine, stroke);
      case XIconKind.heart:
        final p = Path()
          ..moveTo(12, 20.5)
          ..cubicTo(12, 20.5, 3, 14.8, 3, 8.8)
          ..cubicTo(3, 5.6, 5.4, 3.5, 8.2, 3.5)
          ..cubicTo(9.9, 3.5, 11.4, 4.4, 12, 5.7)
          ..cubicTo(12.6, 4.4, 14.1, 3.5, 15.8, 3.5)
          ..cubicTo(18.6, 3.5, 21, 5.6, 21, 8.8)
          ..cubicTo(21, 14.8, 12, 20.5, 12, 20.5)
          ..close();
        canvas.drawPath(p, filled ? fill : stroke);
      case XIconKind.bookmark:
        final p = Path()
          ..moveTo(19, 21)
          ..lineTo(12, 16.5)
          ..lineTo(5, 21)
          ..lineTo(5, 5)
          ..quadraticBezierTo(5, 3, 7, 3)
          ..lineTo(17, 3)
          ..quadraticBezierTo(19, 3, 19, 5)
          ..close();
        canvas.drawPath(p, filled ? fill : stroke);
      case XIconKind.key:
        canvas.drawCircle(const Offset(7.5, 15.5), 4.2, stroke);
        canvas.drawLine(const Offset(10.8, 12.2), const Offset(20.5, 2.5), stroke);
        canvas.drawLine(const Offset(15.5, 7.5), const Offset(18.5, 10.5), stroke);
        canvas.drawLine(const Offset(18.5, 4.5), const Offset(21.2, 7.2), stroke);
      case XIconKind.download:
        final tray = Path()
          ..moveTo(21, 15)
          ..lineTo(21, 19)
          ..quadraticBezierTo(21, 21, 19, 21)
          ..lineTo(5, 21)
          ..quadraticBezierTo(3, 21, 3, 19)
          ..lineTo(3, 15);
        final arrow = Path()
          ..moveTo(7, 10)
          ..lineTo(12, 15)
          ..lineTo(17, 10);
        canvas.drawPath(tray, stroke);
        canvas.drawPath(arrow, stroke);
        canvas.drawLine(const Offset(12, 15), const Offset(12, 3), stroke);
      case XIconKind.book:
        final cover = Path()
          ..moveTo(4, 19.5)
          ..lineTo(4, 4.5)
          ..quadraticBezierTo(4, 2.5, 6.5, 2.5)
          ..lineTo(20, 2.5)
          ..lineTo(20, 21.5)
          ..lineTo(6.5, 21.5)
          ..quadraticBezierTo(4, 21.5, 4, 19.5)
          ..quadraticBezierTo(4, 17.5, 6.5, 17.5)
          ..lineTo(20, 17.5);
        canvas.drawPath(cover, stroke);
      case XIconKind.play:
        final tri = Path()
          ..moveTo(7.5, 5.2)
          ..lineTo(19.2, 12)
          ..lineTo(7.5, 18.8)
          ..close();
        canvas.drawPath(tri, fill);
    }
  }

  @override
  bool shouldRepaint(_XIconPainter old) =>
      old.kind != kind || old.color != color || old.filled != filled;
}
