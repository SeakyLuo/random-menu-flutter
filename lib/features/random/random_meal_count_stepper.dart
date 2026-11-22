import 'package:flutter/material.dart';

import '../../ui/menu_icon.dart';

class MealCountStepper extends StatelessWidget {
  const MealCountStepper({
    super.key,
    required this.label,
    required this.count,
    required this.onChanged,
  });

  static const _capSize = 32.0;
  static const _tapDensity = VisualDensity(horizontal: -1, vertical: -1);
  static double get capInset =>
      (kMinInteractiveDimension +
          _tapDensity.baseSizeAdjustment.dx -
          _capSize) /
      2;

  final String label;
  final int count;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stepButtonStyle =
        IconButton.styleFrom(
          fixedSize: const Size.square(_capSize),
          minimumSize: Size.zero,
          padding: EdgeInsets.zero,
          overlayColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          tapTargetSize: MaterialTapTargetSize.padded,
          visualDensity: _tapDensity,
        ).copyWith(
          foregroundBuilder: (context, states, child) => Center(
            child: SizedBox.square(
              dimension: 28,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color:
                      states.contains(WidgetState.pressed) ||
                          states.contains(WidgetState.focused) ||
                          states.contains(WidgetState.hovered)
                      ? theme.colorScheme.onSurface.withValues(alpha: .1)
                      : Colors.transparent,
                ),
                child: Center(child: child),
              ),
            ),
          ),
        );
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          left: capInset,
          right: capInset,
          child: SizedBox(
            height: _capSize,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: theme.colorScheme.surfaceContainerLow,
                shape: const StadiumBorder(),
              ),
            ),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              style: stepButtonStyle,
              tooltip: '减少一道$label',
              onPressed: onChanged != null && count > 0
                  ? () => onChanged!(count - 1)
                  : null,
              icon: const MenuIcon(Icons.remove, size: 16),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 24),
              child: Text(
                '$count',
                textAlign: TextAlign.center,
                semanticsLabel: '$label $count 道',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              style: stepButtonStyle,
              tooltip: '增加一道$label',
              onPressed: onChanged == null ? null : () => onChanged!(count + 1),
              icon: const MenuIcon(Icons.add, size: 16),
            ),
          ],
        ),
      ],
    );
  }
}
