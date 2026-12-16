/// Card faces and backs, drawn with code (no image files). The suit
/// symbols are simple original shapes: a sword, a wooden club, a coin and a cup.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../engine/cards.dart' as tc;

const suitColors = {
  tc.Suit.espada: Color(0xFF2E5AAC),
  tc.Suit.basto: Color(0xFF3C7A3B),
  tc.Suit.oro: Color(0xFFC9932B),
  tc.Suit.copa: Color(0xFFB23A48),
};

const _faceNames = {10: 'Sota', 11: 'Caballo', 12: 'Rey'};

class PlayingCard extends StatelessWidget {
  final tc.Card? card; // null = face down
  final double width;
  final bool highlight;
  final bool dimmed;
  final VoidCallback? onTap;

  const PlayingCard({super.key, this.card, this.width = 90, this.highlight = false, this.dimmed = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final w = width, hgt = width * 1.5;
    final painted = CustomPaint(
      size: Size(w, hgt),
      painter: card == null ? _BackPainter() : _FacePainter(card!),
    );
    final child = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: w,
      height: hgt,
      transform: Matrix4.translationValues(0, highlight ? -8 : 0, 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(w * 0.08),
        boxShadow: [
          BoxShadow(
            color: highlight ? const Color(0xAAFFE082) : const Color(0x55000000),
            blurRadius: highlight ? 14 : 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Opacity(opacity: dimmed ? 0.55 : 1, child: painted),
    );
    final labelled = Semantics(
      label: card == null ? 'carta boca abajo' : card.toString(),
      button: onTap != null,
      child: child,
    );
    if (onTap == null) return labelled;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(onTap: onTap, child: labelled),
    );
  }
}

class _FacePainter extends CustomPainter {
  final tc.Card card;
  _FacePainter(this.card);

  @override
  void paint(Canvas canvas, Size size) {
    final color = suitColors[card.suit]!;
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.width * 0.08));
    canvas.drawRRect(r, Paint()..color = const Color(0xFFFBF6EA));
    canvas.drawRRect(
        r.deflate(size.width * 0.04),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.width * 0.025);

    _text(canvas, '${card.rank}', Offset(size.width * 0.17, size.height * 0.11), size.width * 0.22, color);
    canvas.save();
    canvas.translate(size.width, size.height);
    canvas.rotate(math.pi);
    _text(canvas, '${card.rank}', Offset(size.width * 0.17, size.height * 0.11), size.width * 0.22, color);
    canvas.restore();

    final face = _faceNames[card.rank];
    final center = Offset(size.width / 2, size.height * (face == null ? 0.5 : 0.45));
    final s = size.width * (face == null ? 0.5 : 0.4);
    _drawSuit(canvas, card.suit, center, s, color);
    if (face != null) {
      _text(canvas, face, Offset(size.width / 2, size.height * 0.75), size.width * 0.14, color, bold: false);
    }
  }

  void _text(Canvas canvas, String t, Offset center, double fontSize, Color color, {bool bold = true}) {
    final tp = TextPainter(
      text: TextSpan(
          text: t,
          style: TextStyle(
              color: color, fontSize: fontSize, fontWeight: bold ? FontWeight.w700 : FontWeight.w500, fontFamily: 'Roboto')),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_FacePainter old) => old.card != card;
}

void _drawSuit(Canvas canvas, tc.Suit suit, Offset c, double s, Color color) {
  final fill = Paint()..color = color;
  final dark = Paint()..color = Color.lerp(color, const Color(0xFF000000), 0.35)!;
  final light = Paint()..color = const Color(0xFFFBF6EA);
  switch (suit) {
    case tc.Suit.oro:
      canvas.drawCircle(c, s * 0.48, dark);
      canvas.drawCircle(c, s * 0.42, fill);
      canvas.drawCircle(
          c,
          s * 0.3,
          Paint()
            ..color = dark.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.05);
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4;
        canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * s * 0.18, s * 0.035, dark);
      }
      canvas.drawCircle(c, s * 0.07, light);
    case tc.Suit.copa:
      final bowl = Path()
        ..moveTo(c.dx - s * 0.38, c.dy - s * 0.4)
        ..lineTo(c.dx + s * 0.38, c.dy - s * 0.4)
        ..quadraticBezierTo(c.dx + s * 0.36, c.dy + s * 0.05, c.dx, c.dy + s * 0.08)
        ..quadraticBezierTo(c.dx - s * 0.36, c.dy + s * 0.05, c.dx - s * 0.38, c.dy - s * 0.4)
        ..close();
      canvas.drawPath(bowl, fill);
      canvas.drawRect(Rect.fromCenter(center: c + Offset(0, -s * 0.36), width: s * 0.76, height: s * 0.07), dark);
      canvas.drawRect(Rect.fromCenter(center: c + Offset(0, s * 0.2), width: s * 0.1, height: s * 0.26), dark);
      canvas.drawOval(Rect.fromCenter(center: c + Offset(0, s * 0.36), width: s * 0.5, height: s * 0.12), fill);
      canvas.drawCircle(c + Offset(-s * 0.12, -s * 0.2), s * 0.05, light);
    case tc.Suit.espada:
      final blade = Path()
        ..moveTo(c.dx, c.dy - s * 0.55)
        ..lineTo(c.dx + s * 0.09, c.dy - s * 0.35)
        ..lineTo(c.dx + s * 0.07, c.dy + s * 0.18)
        ..lineTo(c.dx - s * 0.07, c.dy + s * 0.18)
        ..lineTo(c.dx - s * 0.09, c.dy - s * 0.35)
        ..close();
      canvas.drawPath(blade, fill);
      canvas.drawLine(c + Offset(0, -s * 0.45), c + Offset(0, s * 0.15),
          Paint()
            ..color = light.color
            ..strokeWidth = s * 0.02);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(0, s * 0.22), width: s * 0.5, height: s * 0.08),
              Radius.circular(s * 0.04)),
          dark);
      canvas.drawRect(Rect.fromCenter(center: c + Offset(0, s * 0.36), width: s * 0.08, height: s * 0.22), dark);
      canvas.drawCircle(c + Offset(0, s * 0.5), s * 0.07, fill);
    case tc.Suit.basto:
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(-0.35);
      final club = Path()
        ..moveTo(-s * 0.07, s * 0.5)
        ..lineTo(s * 0.07, s * 0.5)
        ..quadraticBezierTo(s * 0.2, -s * 0.2, s * 0.15, -s * 0.48)
        ..quadraticBezierTo(0, -s * 0.6, -s * 0.15, -s * 0.48)
        ..quadraticBezierTo(-s * 0.2, -s * 0.2, -s * 0.07, s * 0.5)
        ..close();
      canvas.drawPath(club, fill);
      for (final y in [-0.3, -0.05, 0.2]) {
        canvas.drawCircle(Offset(s * (y < 0 ? 0.13 : -0.1), s * y), s * 0.05, dark);
      }
      canvas.drawLine(Offset(-s * 0.02, -s * 0.4), Offset(-s * 0.02, s * 0.4),
          Paint()
            ..color = const Color(0x55FFFFFF)
            ..strokeWidth = s * 0.03);
      canvas.restore();
  }
}

class _BackPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.width * 0.08));
    canvas.drawRRect(r, Paint()..color = const Color(0xFF7A1F2B));
    canvas.save();
    canvas.clipRRect(r.deflate(size.width * 0.07));
    final line = Paint()
      ..color = const Color(0x66F3D9A4)
      ..strokeWidth = 1.2;
    final step = size.width / 6;
    for (var x = -size.height; x < size.width + size.height; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x + size.height, size.height), line);
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), line);
    }
    canvas.restore();
    canvas.drawRRect(
        r.deflate(size.width * 0.07),
        Paint()
          ..color = const Color(0xFFF3D9A4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    _drawSuit(canvas, tc.Suit.oro, size.center(Offset.zero), size.width * 0.35, const Color(0xFFF3D9A4));
  }

  @override
  bool shouldRepaint(_BackPainter old) => false;
}
