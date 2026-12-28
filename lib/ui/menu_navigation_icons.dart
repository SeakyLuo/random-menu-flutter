part of 'menu_icon.dart';

void _drawNavigationIcon(Canvas canvas, Paint pen, _Glyph glyph) {
  final filled = switch (glyph) {
    _Glyph.menuFilled ||
    _Glyph.bookFilled ||
    _Glyph.shopFilled ||
    _Glyph.personFilled => true,
    _ => false,
  };
  void draw(Path shape, [Path? details]) {
    canvas.drawPath(shape, pen);
    if (filled) {
      final interior = details == null
          ? shape
          : Path.combine(PathOperation.difference, shape, details);
      canvas.drawPath(interior, Paint()..color = pen.color);
    } else if (details != null) {
      canvas.drawPath(details, Paint()..color = pen.color);
    }
  }

  switch (glyph) {
    case _Glyph.menu:
    case _Glyph.menuFilled:
      draw(
        Path()..addRRect(
          RRect.fromLTRBR(4, 2.75, 20, 21.25, const Radius.circular(3.5)),
        ),
        Path()
          ..addRRect(
            RRect.fromLTRBR(7.5, 7.25, 16.5, 8.85, const Radius.circular(.8)),
          )
          ..addRRect(
            RRect.fromLTRBR(7.5, 11.25, 16.5, 12.85, const Radius.circular(.8)),
          )
          ..addRRect(
            RRect.fromLTRBR(7.5, 15.25, 13, 16.85, const Radius.circular(.8)),
          ),
      );
    case _Glyph.book:
    case _Glyph.bookFilled:
      draw(
        Path()
          ..moveTo(12, 5.5)
          ..quadraticBezierTo(8, 2.9, 3.8, 4)
          ..quadraticBezierTo(2.5, 4.3, 2.5, 5.8)
          ..lineTo(2.5, 17.6)
          ..quadraticBezierTo(2.5, 19.2, 4, 18.9)
          ..quadraticBezierTo(8, 18, 12, 20.5)
          ..quadraticBezierTo(16, 18, 20, 18.9)
          ..quadraticBezierTo(21.5, 19.2, 21.5, 17.6)
          ..lineTo(21.5, 5.8)
          ..quadraticBezierTo(21.5, 4.3, 20.2, 4)
          ..quadraticBezierTo(16, 2.9, 12, 5.5)
          ..close(),
        Path()..addRRect(
          RRect.fromLTRBR(11.2, 5.5, 12.8, 17.5, const Radius.circular(.8)),
        ),
      );
    case _Glyph.shop:
    case _Glyph.shopFilled:
      draw(
        Path()
          ..moveTo(3, 7.8)
          ..lineTo(5, 4)
          ..quadraticBezierTo(5.4, 3, 6.6, 3)
          ..lineTo(17.4, 3)
          ..quadraticBezierTo(18.6, 3, 19, 4)
          ..lineTo(21, 7.8)
          ..cubicTo(22, 11.5, 16.2, 12.1, 15, 8.6)
          ..cubicTo(14.3, 11.8, 9.7, 11.8, 9, 8.6)
          ..cubicTo(7.8, 12.1, 2, 11.5, 3, 7.8)
          ..close(),
      );
      draw(
        Path()
          ..moveTo(4, 13.8)
          ..quadraticBezierTo(6.6, 14.5, 9, 13)
          ..quadraticBezierTo(12, 14.8, 15, 13)
          ..quadraticBezierTo(17.4, 14.5, 20, 13.8)
          ..lineTo(20, 18.5)
          ..quadraticBezierTo(20, 21, 17.5, 21)
          ..lineTo(6.5, 21)
          ..quadraticBezierTo(4, 21, 4, 18.5)
          ..close(),
        Path()..addRRect(
          RRect.fromLTRBR(8.5, 16.6, 15.5, 18.2, const Radius.circular(.8)),
        ),
      );
    case _Glyph.person:
    case _Glyph.personFilled:
      draw(
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(12, 7), radius: 4.1)),
      );
      draw(
        Path()
          ..moveTo(5.5, 21)
          ..quadraticBezierTo(3.5, 21, 3.9, 19)
          ..cubicTo(5.2, 12.1, 18.8, 12.1, 20.1, 19)
          ..quadraticBezierTo(20.5, 21, 18.5, 21)
          ..close(),
      );
    default:
      throw ArgumentError.value(glyph);
  }
}
