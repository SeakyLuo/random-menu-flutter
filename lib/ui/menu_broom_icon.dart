part of 'menu_icon.dart';

Path _broomPath() => Path()
  ..moveTo(10.25, 9)
  ..lineTo(10.25, 4.25)
  ..cubicTo(10.25, 1.92, 13.75, 1.92, 13.75, 4.25)
  ..lineTo(13.75, 9)
  ..addRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTRB(3.5, 9, 20.5, 12),
      const Radius.circular(.75),
    ),
  )
  ..moveTo(5.5, 12)
  ..lineTo(3.6, 20.6)
  ..quadraticBezierTo(3.4, 21.5, 4.4, 21.5)
  ..lineTo(19.6, 21.5)
  ..quadraticBezierTo(20.6, 21.5, 20.4, 20.6)
  ..lineTo(18.5, 12)
  ..moveTo(7.3, 21.5)
  ..lineTo(8, 16.5);
