import 'package:flutter/material.dart';

ButtonStyle menuSheetButtonStyle(
  BuildContext context, {
  bool secondary = false,
}) {
  final theme = Theme.of(context);
  final colors = theme.colorScheme;
  final dark = theme.brightness == Brightness.dark;
  return FilledButton.styleFrom(
    minimumSize: const Size(48, 48),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    backgroundColor: !secondary
        ? null
        : dark
        ? Color.alphaBlend(
            colors.primary.withValues(alpha: .14),
            colors.surface,
          )
        : const Color(0xffe5f6ed),
    foregroundColor: !secondary
        ? null
        : dark
        ? colors.primary
        : const Color(0xff00563d),
  );
}
