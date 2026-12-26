import 'package:flutter/material.dart';
import '../../ui/menu_icon.dart';

class VisitNote extends StatelessWidget {
  const VisitNote(this.note, {super.key, this.compact = false});

  final String note;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Text(
      '“$note”',
      style: TextStyle(
        fontSize: 14,
        height: compact ? 1.5 : 1.6,
        fontWeight: FontWeight.w400,
        color: colors.onSurface,
      ),
    );
    if (compact) return text;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: MenuIcon(
            Icons.edit_note,
            size: 18,
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: text),
      ],
    );
  }
}
