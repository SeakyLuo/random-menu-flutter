import 'menu_icon.dart';
import 'menu_scroll_title.dart';
export 'menu_scroll_title.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'glass_surface.dart';
import 'menu_dialog.dart';

class MenuAppBar extends StatelessWidget {
  const MenuAppBar({
    super.key,
    required this.title,
    this.onTitleTap,
    this.actions = const [],
    this.compact = true,
    this.actionsSpacing = 8,
  });
  final String title;
  final VoidCallback? onTitleTap;
  final List<Widget> actions;
  final bool compact;
  final double actionsSpacing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: compact ? 0 : 4),
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: compact ? 48 : 52),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: compact ? 0 : 4),
        child: Row(
          spacing: actionsSpacing,
          children: [
            Expanded(
              child: MenuScrollTitle(
                onTap: onTitleTap,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontSize: 20,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ),
            ...actions,
          ],
        ),
      ),
    ),
  );
}

class MenuPage extends StatelessWidget {
  const MenuPage({
    super.key,
    required this.title,
    this.onTitleTap,
    this.actions = const [],
    this.compactHeader = true,
    this.actionsSpacing = 8,
    this.maxWidth = 600,
    required this.child,
  });
  final String title;
  final VoidCallback? onTitleTap;
  final List<Widget> actions;
  final bool compactHeader;
  final double actionsSpacing;
  final double maxWidth;
  final Widget child;
  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: MenuAppBar(
                title: title,
                onTitleTap: onTitleTap,
                actions: actions,
                compact: compactHeader,
                actionsSpacing: actionsSpacing,
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    ),
  );
}

class MenuPullToRefresh extends StatelessWidget {
  const MenuPullToRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () async {
      await performAction(context, onRefresh);
    },
    child: child,
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.actionIcon,
    this.actions = const [],
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    this.physics,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? actionIcon;
  final List<Widget> actions;
  final EdgeInsetsGeometry padding;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 33,
          backgroundColor: colors.primary.withValues(alpha: .12),
          child: MenuIcon(icon, size: 32, color: colors.primary),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        EmptyStateHint(message, textAlign: TextAlign.center),
        if (actionLabel != null || actions.isNotEmpty)
          const SizedBox(height: 24),
        if (actionLabel case final label?)
          FilledButton.icon(
            onPressed: onAction,
            icon: actionIcon == null ? null : MenuIcon(actionIcon!, size: 19),
            label: Text(label),
          ),
        ...actions,
      ],
    );
    if (physics != null) {
      return CustomScrollView(
        physics: physics,
        primary: false,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: padding,
              child: Center(child: content),
            ),
          ),
        ],
      );
    }
    return Center(
      child: SingleChildScrollView(
        padding: padding,
        primary: false,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: content,
      ),
    );
  }
}

class EmptyStateHint extends StatelessWidget {
  const EmptyStateHint(this.message, {super.key, this.textAlign});

  final String message;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Text(
    message,
    textAlign: textAlign,
    style: TextStyle(
      fontSize: 14,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}

OverlayEntry? _toast;
Timer? _toastTimer;
VoidCallback showToast(
  BuildContext context,
  String message, {
  String actionLabel = '撤销',
  VoidCallback? onAction,
}) {
  _toastTimer?.cancel();
  _toast?.remove();
  late final OverlayEntry entry;
  void dismiss() {
    if (_toast != entry) return;
    _toastTimer?.cancel();
    entry.remove();
    _toast = null;
  }

  entry = OverlayEntry(
    builder: (context) => Positioned(
      left: 24,
      right: 24,
      bottom: MediaQuery.viewInsetsOf(context).bottom + 110,
      child: IgnorePointer(
        ignoring: onAction == null,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Material(
              color: Colors.transparent,
              child: GlassSurface(
                radius: 18,
                child: Padding(
                  padding: onAction == null
                      ? const EdgeInsets.symmetric(horizontal: 20, vertical: 14)
                      : const EdgeInsetsDirectional.fromSTEB(20, 4, 10, 4),
                  child: onAction == null
                      ? Text(message, textAlign: TextAlign.center)
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(child: Text(message)),
                            const SizedBox(width: 6),
                            TextButton(
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                              ),
                              onPressed: () {
                                dismiss();
                                onAction();
                              },
                              child: Text(actionLabel),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  _toast = entry;
  Overlay.of(context, rootOverlay: true).insert(entry);
  _toastTimer = Timer(Duration(seconds: onAction == null ? 3 : 5), dismiss);
  return dismiss;
}

Future<bool> performAction(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
  bool showErrorToast = true,
}) async {
  try {
    await action();
    if (context.mounted && success != null) showToast(context, success);
    return true;
  } catch (error, stack) {
    debugPrint('Menu action failed: $error\n$stack');
    if (showErrorToast && context.mounted) showToast(context, '操作未完成，请重试');
    return false;
  }
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String cancelLabel = '取消',
  String confirmLabel = '删除',
  bool destructive = true,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => MenuDialog(
        title: title,
        description: message,
        actions: Row(
          children: [
            Expanded(
              child: MenuDialogButton(
                label: cancelLabel,
                role: MenuDialogRole.secondary,
                onPressed: () => Navigator.pop(context, false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: MenuDialogButton(
                label: confirmLabel,
                role: destructive
                    ? MenuDialogRole.destructive
                    : MenuDialogRole.primary,
                onPressed: () => Navigator.pop(context, true),
              ),
            ),
          ],
        ),
      ),
    ) ==
    true;

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 12),
    child: Row(
      crossAxisAlignment: trailing is Text
          ? CrossAxisAlignment.baseline
          : CrossAxisAlignment.center,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

String money(double value) => value == value.truncateToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(2);
String dayLabel(DateTime date) => '${date.year}年${date.month}月${date.day}日';
