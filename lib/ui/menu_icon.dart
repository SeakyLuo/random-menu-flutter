import 'package:flutter/material.dart';
part 'menu_broom_icon.dart';
part 'menu_icon_mapping.dart';
part 'menu_navigation_icons.dart';

// Aurai's icon language: a 24-point grid, 1.5-point rounded strokes.
// Navigation uses filled silhouettes for the selected tab.
class MenuIcon extends StatelessWidget {
  const MenuIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
  });
  final IconData icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;
  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final dimension = size ?? theme.size ?? 24;
    return Semantics(
      label: semanticLabel,
      child: SizedBox.square(
        dimension: dimension,
        child: CustomPaint(
          painter: _MenuIconPainter(
            _glyphFor(icon),
            color ?? theme.color ?? Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _MenuIconPainter extends CustomPainter {
  const _MenuIconPainter(this.glyph, this.color);
  final _Glyph glyph;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void path(Path value) => canvas.drawPath(value, pen);
    void line(double x1, double y1, double x2, double y2) =>
        canvas.drawLine(Offset(x1, y1), Offset(x2, y2), pen);
    void box(double x, double y, double w, double h, double r) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
          pen,
        );
    switch (glyph) {
      case _Glyph.dice:
        box(3, 3, 18, 18, 5);
        final dot = Paint()..color = color;
        for (final position in [7.75, 12.0, 16.25]) {
          canvas.drawCircle(Offset(position, position), 1.4, dot);
        }
      case _Glyph.cutlery:
        path(
          Path()
            ..moveTo(3.5, 3.5)
            ..lineTo(3.5, 8)
            ..cubicTo(3.5, 12, 9.5, 12, 9.5, 8)
            ..lineTo(9.5, 3.5)
            ..moveTo(6.5, 3.5)
            ..lineTo(6.5, 20.5)
            ..moveTo(19.5, 20.5)
            ..lineTo(19.5, 3.5)
            ..cubicTo(16, 5, 14.5, 8.5, 14.5, 12.5)
            ..lineTo(19.5, 12.5),
        );
      case _Glyph.random:
        path(
          Path()
            ..moveTo(3, 6)
            ..lineTo(6, 6)
            ..cubicTo(10, 6, 14, 18, 18, 18)
            ..lineTo(21, 18)
            ..moveTo(18, 15)
            ..lineTo(21, 18)
            ..lineTo(18, 21)
            ..moveTo(3, 18)
            ..lineTo(6, 18)
            ..cubicTo(8, 18, 9, 15.5, 10.5, 13.5)
            ..moveTo(13.5, 10.5)
            ..cubicTo(15, 8.5, 16, 6, 18, 6)
            ..lineTo(21, 6)
            ..moveTo(18, 3)
            ..lineTo(21, 6)
            ..lineTo(18, 9),
        );
      case _Glyph.circle:
        canvas.drawCircle(const Offset(12, 12), 9, pen);
      case _Glyph.reset:
        path(
          Path()
            ..moveTo(20, 8)
            ..cubicTo(17, 2, 8, 2, 4, 8)
            ..moveTo(4, 3)
            ..lineTo(4, 8)
            ..lineTo(9, 8)
            ..moveTo(4, 16)
            ..cubicTo(7, 22, 16, 22, 20, 16)
            ..moveTo(20, 21)
            ..lineTo(20, 16)
            ..lineTo(15, 16),
        );
      case _Glyph.book:
      case _Glyph.bookFilled:
      case _Glyph.shop:
      case _Glyph.shopFilled:
      case _Glyph.menu:
      case _Glyph.menuFilled:
      case _Glyph.person:
      case _Glyph.personFilled:
        _drawNavigationIcon(canvas, pen, glyph);
      case _Glyph.bowl:
        path(
          Path()
            ..moveTo(3.5, 12)
            ..cubicTo(4, 18, 7, 21, 12, 21)
            ..cubicTo(17, 21, 20, 18, 20.5, 12)
            ..close()
            ..moveTo(8, 7.5)
            ..cubicTo(6, 5.5, 10, 4.5, 8, 2.5)
            ..moveTo(13, 7.5)
            ..cubicTo(11, 5.5, 15, 4.5, 13, 2.5)
            ..moveTo(18, 7.5)
            ..lineTo(20, 4.5),
        );
      case _Glyph.funnel:
        path(
          Path()
            ..moveTo(4.5, 3.75)
            ..lineTo(19.5, 3.75)
            ..quadraticBezierTo(22, 3.75, 20.5, 6)
            ..lineTo(14.25, 13)
            ..lineTo(14.25, 18.5)
            ..quadraticBezierTo(14.25, 19.3, 13.5, 19.6)
            ..lineTo(11, 20.7)
            ..quadraticBezierTo(9.75, 21.2, 9.75, 19.8)
            ..lineTo(9.75, 13)
            ..lineTo(3.5, 6)
            ..quadraticBezierTo(2, 3.75, 4.5, 3.75)
            ..close(),
        );
      case _Glyph.list:
        for (final y in [6.0, 12.0, 18.0]) {
          line(9, y, 21, y);
          canvas.drawCircle(Offset(4, y), .7, pen);
        }
      case _Glyph.filter:
        line(3, 6, 21, 6);
        line(6, 12, 18, 12);
        line(10, 18, 14, 18);
      case _Glyph.search:
      case _Glyph.searchOff:
        canvas.drawCircle(const Offset(10.25, 10.25), 7.5, pen);
        line(15.55, 15.55, 21.25, 21.25);
        if (glyph == _Glyph.searchOff) {
          line(8, 8, 13, 13);
          line(13, 8, 8, 13);
        }
      case _Glyph.heart:
      case _Glyph.heartFilled:
        if (glyph == _Glyph.heartFilled) pen.style = PaintingStyle.fill;
        path(
          Path()
            ..moveTo(12, 20.5)
            ..cubicTo(8, 17, 3, 13.5, 3, 9)
            ..cubicTo(3, 3, 10, 2.5, 12, 7)
            ..cubicTo(14, 2.5, 21, 3, 21, 9)
            ..cubicTo(21, 13.5, 16, 17, 12, 20.5)
            ..close(),
        );
      case _Glyph.plus:
        line(12, 4, 12, 20);
        line(4, 12, 20, 12);
      case _Glyph.minus:
        line(4, 12, 20, 12);
      case _Glyph.photo:
      case _Glyph.brokenPhoto:
        box(2.5, 3.5, 19, 17, 4);
        canvas.drawCircle(const Offset(8, 8.5), 1.6, pen);
        path(
          Path()
            ..moveTo(3.5, 18.75)
            ..lineTo(8, 14.25)
            ..quadraticBezierTo(9.25, 13, 10.5, 14.25)
            ..lineTo(11.5, 15.25)
            ..lineTo(15.25, 10.75)
            ..quadraticBezierTo(16.75, 9, 18, 10.75)
            ..lineTo(21.5, 15.75),
        );
        if (glyph == _Glyph.brokenPhoto) line(3, 3, 21, 21);
      case _Glyph.photoStack:
        path(
          Path()
            ..moveTo(17, 3)
            ..lineTo(5, 3)
            ..quadraticBezierTo(3, 3, 3, 5)
            ..lineTo(3, 17),
        );
        box(7, 7, 14, 14, 2.5);
        canvas.drawCircle(const Offset(11, 11), 1.25, pen);
        path(
          Path()
            ..moveTo(7, 18)
            ..lineTo(13, 14)
            ..lineTo(16, 17)
            ..lineTo(18, 15)
            ..lineTo(21, 18),
        );
      case _Glyph.back:
        path(
          Path()
            ..moveTo(11, 5)
            ..lineTo(4, 12)
            ..lineTo(11, 19)
            ..moveTo(4, 12)
            ..lineTo(20, 12),
        );
      case _Glyph.next:
        path(
          Path()
            ..moveTo(9, 5)
            ..lineTo(16, 12)
            ..lineTo(9, 19),
        );
      case _Glyph.chevronDown:
        path(
          Path()
            ..moveTo(6, 9)
            ..lineTo(12, 15)
            ..lineTo(18, 9),
        );
      case _Glyph.chevronUp:
        path(
          Path()
            ..moveTo(6, 15)
            ..lineTo(12, 9)
            ..lineTo(18, 15),
        );
      case _Glyph.close:
        line(6, 6, 18, 18);
        line(18, 6, 6, 18);
      case _Glyph.check:
        path(
          Path()
            ..moveTo(3, 12)
            ..lineTo(9, 18)
            ..lineTo(21, 6),
        );
      case _Glyph.checkCircle:
        canvas.drawCircle(const Offset(12, 12), 9, pen);
        path(
          Path()
            ..moveTo(7, 12)
            ..lineTo(10.5, 15.5)
            ..lineTo(17, 8.5),
        );
      case _Glyph.broom:
        path(_broomPath());
      case _Glyph.trash:
        line(2.75, 6.25, 21.25, 6.25);
        path(
          Path()
            ..moveTo(8, 6.25)
            ..lineTo(9.25, 3)
            ..lineTo(14.75, 3)
            ..lineTo(16, 6.25)
            ..moveTo(4.5, 6.25)
            ..lineTo(5.4, 18.5)
            ..quadraticBezierTo(5.6, 21, 8, 21)
            ..lineTo(16, 21)
            ..quadraticBezierTo(18.4, 21, 18.6, 18.5)
            ..lineTo(19.5, 6.25),
        );
        line(10, 10, 10, 17);
        line(14, 10, 14, 17);
      case _Glyph.edit:
        path(
          Path()
            ..moveTo(4, 15.5)
            ..lineTo(15.5, 4)
            ..quadraticBezierTo(17, 2.5, 18.5, 4)
            ..lineTo(20, 5.5)
            ..quadraticBezierTo(21.5, 7, 20, 8.5)
            ..lineTo(8.5, 20)
            ..lineTo(3, 21)
            ..close()
            ..moveTo(13.5, 6)
            ..lineTo(18, 10.5),
        );
      case _Glyph.note:
        box(5, 3, 15, 18, 2.5);
        line(8.5, 3, 8.5, 21);
        for (final y in [7.0, 12.0, 17.0]) {
          line(3.5, y, 6.5, y);
        }
        line(11.5, 8, 17, 8);
        line(11.5, 12, 17, 12);
        line(11.5, 16, 15, 16);
      case _Glyph.blocked:
        canvas.drawCircle(const Offset(12, 12), 9, pen);
        line(5.5, 5.5, 18.5, 18.5);
      case _Glyph.appearance:
        path(
          Path()
            ..moveTo(10, 3)
            ..cubicTo(5.8, 3.7, 3, 7.2, 3, 11.5)
            ..cubicTo(3, 16.5, 6.8, 20.5, 11.8, 20.5)
            ..cubicTo(16, 20.5, 19.5, 17.8, 20.5, 14)
            ..cubicTo(17.3, 15.3, 13.7, 14.6, 11.4, 12)
            ..cubicTo(9.1, 9.5, 8.6, 6, 10, 3)
            ..close(),
        );
        line(17.5, 3, 17.5, 9);
        line(14.5, 6, 20.5, 6);
      case _Glyph.sparkle:
        path(
          Path()
            ..moveTo(12, 3)
            ..quadraticBezierTo(12, 11, 4, 12)
            ..quadraticBezierTo(12, 13, 12, 21)
            ..quadraticBezierTo(12, 13, 20, 12)
            ..quadraticBezierTo(12, 11, 12, 3)
            ..close(),
        );
        line(20, 2, 20, 6);
        line(18, 4, 22, 4);
      case _Glyph.export:
      case _Glyph.import:
        path(
          Path()
            ..moveTo(4, 13)
            ..lineTo(4, 20)
            ..lineTo(20, 20)
            ..lineTo(20, 13),
        );
        if (glyph == _Glyph.export) {
          path(
            Path()
              ..moveTo(12, 15)
              ..lineTo(12, 3)
              ..moveTo(7, 8)
              ..lineTo(12, 3)
              ..lineTo(17, 8),
          );
        } else {
          path(
            Path()
              ..moveTo(12, 3)
              ..lineTo(12, 15)
              ..moveTo(7, 10)
              ..lineTo(12, 15)
              ..lineTo(17, 10),
          );
        }
      case _Glyph.archive:
        box(3, 3, 18, 5, 1.5);
        box(5, 8, 14, 13, 2);
        line(9, 12, 15, 12);
      case _Glyph.link:
        path(
          Path()
            ..moveTo(10, 14)
            ..lineTo(14, 10)
            ..moveTo(8, 16)
            ..lineTo(6.5, 17.5)
            ..cubicTo(2, 22, 0, 15, 4, 12)
            ..lineTo(8, 8)
            ..cubicTo(10, 6, 13, 7, 13.5, 8.5)
            ..moveTo(16, 8)
            ..lineTo(17.5, 6.5)
            ..cubicTo(22, 2, 24, 9, 20, 12)
            ..lineTo(16, 16)
            ..cubicTo(14, 18, 11, 17, 10.5, 15.5),
        );
      case _Glyph.calendar:
        box(3, 5, 18, 16, 2.5);
        line(3, 10, 21, 10);
        line(8, 2.5, 8, 7);
        line(16, 2.5, 16, 7);
        line(7, 14, 10, 14);
        line(14, 14, 17, 14);
        line(7, 17.5, 10, 17.5);
      case _Glyph.pin:
        path(
          Path()
            ..moveTo(11.3, 21)
            ..cubicTo(8.5, 18.4, 4.5, 13.4, 4.5, 9.75)
            ..cubicTo(4.5, -.25, 19.5, -.25, 19.5, 9.75)
            ..cubicTo(19.5, 13.4, 15.5, 18.4, 12.7, 21)
            ..quadraticBezierTo(12, 21.6, 11.3, 21)
            ..close(),
        );
        canvas.drawCircle(const Offset(12, 9.75), 2.8, pen);
      case _Glyph.clock:
        path(
          Path()
            ..addArc(const Rect.fromLTRB(3, 3, 21, 21), 3.55, 5.55)
            ..moveTo(3.25, 3.75)
            ..lineTo(3.25, 8.5)
            ..lineTo(8, 8.5)
            ..moveTo(12, 6.75)
            ..lineTo(12, 12)
            ..lineTo(16, 14.5),
        );
      case _Glyph.sort:
        path(
          Path()
            ..moveTo(7, 4)
            ..lineTo(7, 20)
            ..moveTo(4, 7)
            ..lineTo(7, 4)
            ..lineTo(10, 7)
            ..moveTo(17, 4)
            ..lineTo(17, 20)
            ..moveTo(14, 17)
            ..lineTo(17, 20)
            ..lineTo(20, 17),
        );
      case _Glyph.more:
        for (final x in [5.0, 12.0, 19.0]) {
          canvas.drawCircle(Offset(x, 12), 1.3, Paint()..color = color);
        }
      case _Glyph.people:
        canvas.drawCircle(const Offset(9, 7), 3, pen);
        path(
          Path()
            ..moveTo(2.5, 20)
            ..cubicTo(2.5, 11, 15.5, 11, 15.5, 20)
            ..moveTo(16, 4.5)
            ..cubicTo(20.5, 4.5, 20.5, 10, 16, 10)
            ..moveTo(18, 13)
            ..cubicTo(21, 13.5, 22, 16, 22, 19),
        );
      case _Glyph.chart:
        path(
          Path()
            ..moveTo(10.5, 4.5)
            ..arcToPoint(
              const Offset(19.5, 13.5),
              radius: const Radius.circular(9),
              largeArc: true,
              clockwise: false,
            )
            ..lineTo(10.5, 13.5)
            ..close()
            ..moveTo(13.5, 2.5)
            ..arcToPoint(
              const Offset(21.5, 10.5),
              radius: const Radius.circular(8),
            )
            ..lineTo(13.5, 10.5)
            ..close(),
        );
      case _Glyph.camera:
        path(
          Path()
            ..moveTo(4, 6)
            ..lineTo(7, 6)
            ..lineTo(9, 3)
            ..lineTo(15, 3)
            ..lineTo(17, 6)
            ..lineTo(20, 6)
            ..quadraticBezierTo(22, 6, 22, 8)
            ..lineTo(22, 18)
            ..quadraticBezierTo(22, 20, 20, 20)
            ..lineTo(4, 20)
            ..quadraticBezierTo(2, 20, 2, 18)
            ..lineTo(2, 8)
            ..quadraticBezierTo(2, 6, 4, 6)
            ..close(),
        );
        canvas.drawCircle(const Offset(12, 12.5), 4, pen);
      case _Glyph.crop:
        path(
          Path()
            ..moveTo(6, 2)
            ..lineTo(6, 18)
            ..lineTo(22, 18)
            ..moveTo(2, 6)
            ..lineTo(18, 6)
            ..lineTo(18, 22),
        );
      case _Glyph.dragDots:
        final dot = Paint()..color = color;
        for (final x in [9.0, 15.0]) {
          for (final y in [6.0, 12.0, 18.0]) {
            canvas.drawCircle(Offset(x, y), 1.35, dot);
          }
        }
      case _Glyph.drag:
        line(5, 9, 19, 9);
        line(5, 15, 19, 15);
      case _Glyph.eye:
      case _Glyph.eyeOff:
        path(
          Path()
            ..moveTo(2.5, 12)
            ..cubicTo(7, 4.5, 17, 4.5, 21.5, 12)
            ..cubicTo(17, 19.5, 7, 19.5, 2.5, 12),
        );
        canvas.drawCircle(const Offset(12, 12), 2.7, pen);
        if (glyph == _Glyph.eyeOff) line(4, 4, 20, 20);
      case _Glyph.copy:
        box(7, 7, 14, 14, 2.5);
        path(
          Path()
            ..moveTo(17, 4)
            ..lineTo(17, 3)
            ..lineTo(3, 3)
            ..lineTo(3, 17)
            ..lineTo(4, 17),
        );
      case _Glyph.plusCircle:
      case _Glyph.minusCircle:
        canvas.drawCircle(const Offset(12, 12), 9, pen);
        line(8, 12, 16, 12);
        if (glyph == _Glyph.plusCircle) line(12, 8, 12, 16);
      case _Glyph.tag:
      case _Glyph.tagAdd:
        if (glyph == _Glyph.tagAdd) {
          canvas.save();
          canvas.translate(0, 3);
          canvas.scale(.8);
        }
        path(
          Path()
            ..moveTo(3, 3)
            ..lineTo(12, 3)
            ..lineTo(21, 12)
            ..lineTo(12, 21)
            ..lineTo(3, 12)
            ..close(),
        );
        canvas.drawCircle(const Offset(7.5, 7.5), 1.2, pen);
        if (glyph == _Glyph.tagAdd) {
          canvas.restore();
          line(16, 5, 22, 5);
          line(19, 2, 19, 8);
        }
      case _Glyph.hourglass:
        path(
          Path()
            ..moveTo(5, 3)
            ..lineTo(19, 3)
            ..lineTo(19, 6)
            ..lineTo(12, 12)
            ..lineTo(19, 18)
            ..lineTo(19, 21)
            ..lineTo(5, 21)
            ..lineTo(5, 18)
            ..lineTo(12, 12)
            ..lineTo(5, 6)
            ..close(),
        );
      case _Glyph.merge:
        path(
          Path()
            ..moveTo(5, 20)
            ..lineTo(5, 16)
            ..quadraticBezierTo(5, 12, 12, 10)
            ..moveTo(19, 20)
            ..lineTo(19, 16)
            ..quadraticBezierTo(19, 12, 12, 10)
            ..lineTo(12, 4)
            ..moveTo(8, 8)
            ..lineTo(12, 4)
            ..lineTo(16, 8),
        );
      case _Glyph.split:
        path(
          Path()
            ..moveTo(12, 20)
            ..lineTo(12, 16)
            ..quadraticBezierTo(12, 12, 5, 10)
            ..lineTo(5, 4)
            ..moveTo(12, 16)
            ..quadraticBezierTo(12, 12, 19, 10)
            ..lineTo(19, 4)
            ..moveTo(2, 7)
            ..lineTo(5, 4)
            ..lineTo(8, 7)
            ..moveTo(16, 7)
            ..lineTo(19, 4)
            ..lineTo(22, 7),
        );
      case _Glyph.visitsDescending:
      case _Glyph.priceDescending:
        if (glyph == _Glyph.visitsDescending) {
          line(3, 4, 3, 20);
          line(7.5, 9, 7.5, 20);
          line(12, 14, 12, 20);
        } else {
          path(
            Path()
              ..moveTo(2.5, 5)
              ..lineTo(8, 11)
              ..lineTo(13.5, 5)
              ..moveTo(8, 11)
              ..lineTo(8, 20),
          );
          line(3.5, 11, 12.5, 11);
          line(3.5, 15, 12.5, 15);
        }
        line(18.5, 4, 18.5, 20);
        path(
          Path()
            ..moveTo(15.5, 17)
            ..lineTo(18.5, 20)
            ..lineTo(21.5, 17),
        );
      case _Glyph.arrowUp:
      case _Glyph.arrowDown:
        final down = glyph == _Glyph.arrowDown;
        final y = down ? 19.0 : 5.0;
        line(12, down ? 4 : 20, 12, y);
        path(
          Path()
            ..moveTo(6, down ? 13 : 11)
            ..lineTo(12, y)
            ..lineTo(18, down ? 13 : 11),
        );
    }
  }

  @override
  bool shouldRepaint(_MenuIconPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}
