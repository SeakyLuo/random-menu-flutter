import 'package:flutter/material.dart';
import 'menu_icon.dart';
import 'widgets.dart';

AppBar searchAppBar(
  BuildContext context, {
  required bool hasHistory,
  required bool managing,
  required VoidCallback? onManage,
  required VoidCallback? onClear,
}) {
  final color = Theme.of(context).colorScheme.onSurfaceVariant;
  Widget control(String label, IconData icon, VoidCallback? action) =>
      IconButton(
        tooltip: label,
        onPressed: action,
        color: color,
        icon: MenuIcon(icon),
      );

  return AppBar(
    title: MenuScrollTitle(child: const Text('搜索')),
    actions: [
      if (managing)
        control('清空搜索历史', Icons.cleaning_services_outlined, onClear),
      if (hasHistory)
        control(
          managing ? '完成' : '管理搜索历史',
          managing ? Icons.check : Icons.edit_outlined,
          onManage,
        ),
    ],
  );
}

class SearchDiscovery extends StatelessWidget {
  const SearchDiscovery({
    super.key,
    required this.libraryEmpty,
    required this.bottom,
    required this.history,
    required this.managing,
    required this.busy,
    required this.onHistory,
    required this.onRemove,
    required this.onCreate,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.createLabel,
  });

  final IconData emptyIcon;
  final String emptyTitle, emptyMessage, createLabel;
  final bool libraryEmpty;
  final double bottom;
  final List<String> history;
  final bool managing;
  final bool busy;
  final ValueChanged<String> onHistory;
  final ValueChanged<String> onRemove;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return _SearchEntrance(
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(20, 12, 20, bottom),
        children: [
          if (history.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: EmptyStateHint('搜索过的关键词会留在这里'),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final term in history)
                  _KeywordChip(
                    label: term,
                    onPressed: busy || managing ? null : () => onHistory(term),
                    removable: managing,
                    onDeleted: busy ? null : () => onRemove(term),
                  ),
              ],
            ),
          if (libraryEmpty)
            EmptyState(
              icon: emptyIcon,
              title: emptyTitle,
              message: emptyMessage,
              actionIcon: Icons.add,
              actionLabel: createLabel,
              onAction: onCreate,
            ),
        ],
      ),
    );
  }
}

class _SearchEntrance extends StatelessWidget {
  const _SearchEntrance({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final animation = ModalRoute.of(context)!.animation!.drive(
      CurveTween(curve: const Interval(.12, 1, curve: Curves.easeOutCubic)),
    );
    return FadeTransition(
      opacity: animation,
      child: AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, 24 * (1 - animation.value)),
          child: child,
        ),
      ),
    );
  }
}

class _KeywordChip extends StatelessWidget {
  const _KeywordChip({
    required this.label,
    required this.onPressed,
    this.removable = false,
    this.onDeleted,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool removable;
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final background = dark ? const Color(0xff273138) : const Color(0xffe4eee8);
    final foreground = dark ? const Color(0xffc4d0d8) : const Color(0xff39424c);
    return InputChip(
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      labelStyle: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: foreground,
      ),
      elevation: 0,
      pressElevation: 0,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.all(6),
      backgroundColor: background,
      disabledColor: background,
      side: BorderSide.none,
      surfaceTintColor: Colors.transparent,
      shape: const StadiumBorder(),
      onPressed: onPressed,
      onDeleted: removable ? onDeleted : null,
      deleteButtonTooltipMessage: '删除搜索历史$label',
      deleteIcon: MenuIcon(Icons.close, size: 16, color: foreground),
    );
  }
}
