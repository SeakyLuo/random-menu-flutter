import 'package:flutter/material.dart';

class RecipeSelectionBadge extends StatelessWidget {
  const RecipeSelectionBadge({
    super.key,
    required this.hasPhoto,
    required this.tooltip,
    required this.selected,
    required this.onPressed,
  });

  final bool hasPhoto;
  final String tooltip;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final restingColor = hasPhoto ? Colors.white : colors.onSurfaceVariant;
    final restingFill = hasPhoto
        ? const Color(0x61000000)
        : colors.surfaceContainerHigh;
    final restingBorder = hasPhoto
        ? const Color(0x6bffffff)
        : colors.outlineVariant;
    final target = selected ? 1.0 : 0.0;
    return IconButton(
      tooltip: tooltip,
      isSelected: selected,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(48),
        padding: EdgeInsets.zero,
        foregroundColor: restingColor,
      ),
      onPressed: onPressed,
      icon: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: target, end: target),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeInOutCubic,
          builder: (context, progress, _) => CustomPaint(
            size: const Size.square(32),
            painter: _RecipeSelectionPainter(
              progress: progress,
              fill: Color.lerp(restingFill, colors.primary, progress)!,
              border: Color.lerp(restingBorder, colors.primary, progress)!,
              color: Color.lerp(restingColor, colors.onPrimary, progress)!,
            ),
          ),
        ),
      ),
    );
  }
}

class _RecipeSelectionPainter extends CustomPainter {
  const _RecipeSelectionPainter({
    required this.progress,
    required this.fill,
    required this.border,
    required this.color,
  });

  final double progress;
  final Color fill, border, color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32, size.height / 32);
    const badgeCenter = Offset(16, 16);
    canvas.drawCircle(badgeCenter, 16, Paint()..color = fill);
    canvas.drawCircle(
      badgeCenter,
      15.5,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke,
    );
    canvas.translate(4, 4);
    const center = Offset(12, 12);
    final start = Offset.lerp(
      const Offset(5.7, 12),
      const Offset(5, 12),
      progress,
    )!;
    final joint = Offset.lerp(center, const Offset(10, 17), progress)!;
    final end = Offset.lerp(
      const Offset(18.3, 12),
      const Offset(19.5, 7.5),
      progress,
    )!;
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35 + .75 * progress
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(start.dx, start.dy)
        ..lineTo(joint.dx, joint.dy)
        ..lineTo(end.dx, end.dy),
      pen,
    );
    final arm = 6.3 * (1 - progress);
    canvas.drawLine(
      joint.translate(0, -arm),
      joint.translate(0, arm),
      pen..color = color.withValues(alpha: 1 - progress),
    );
  }

  @override
  bool shouldRepaint(_RecipeSelectionPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      fill != oldDelegate.fill ||
      border != oldDelegate.border ||
      color != oldDelegate.color;
}
