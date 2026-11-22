import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../ui/library_widgets.dart';
import '../../ui/menu_bottom_sheet.dart';
import '../../ui/menu_field_label.dart';
import '../../ui/menu_icon.dart';
import '../../ui/menu_tag.dart';
import '../../ui/widgets.dart';

Future<String?> showMealTemplateSheet(
  BuildContext context, {
  required Map<String, MealCounts> templates,
  required String? Function(String, String) tagFor,
  required String selected,
  required String Function(String) labelFor,
}) => showMenuBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
  clipBehavior: Clip.antiAlias,
  constraints: BoxConstraints(
    maxWidth: 560,
    maxHeight: MediaQuery.sizeOf(context).height * .65,
  ),
  builder: (_) => _MealTemplateSheet(
    templates: templates,
    tagFor: tagFor,
    selected: selected,
    labelFor: labelFor,
  ),
);

class _MealTemplateSheet extends StatelessWidget {
  const _MealTemplateSheet({
    required this.templates,
    required this.tagFor,
    required this.selected,
    required this.labelFor,
  });

  final Map<String, MealCounts> templates;
  final String? Function(String, String) tagFor;
  final String selected;
  final String Function(String) labelFor;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: MenuAppBar(
            title: '选择配餐模板',
            actionsSpacing: 0,
            actions: [
              PageActionButton(
                icon: Icons.close,
                label: '关闭模板选择',
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        Flexible(
          child: MealTemplateList(
            templates: templates,
            labelFor: labelFor,
            tagFor: tagFor,
            selected: selected,
            shrinkWrap: true,
            onOpen: (key) => Navigator.pop(context, key),
          ),
        ),
      ],
    ),
  );
}

class MealTemplateList extends StatelessWidget {
  const MealTemplateList({
    super.key,
    required this.templates,
    required this.labelFor,
    required this.tagFor,
    required this.onOpen,
    this.selected,
    this.defaultTemplate,
    this.onMore,
    this.shrinkWrap = false,
    this.bottom = 16,
  });

  final Map<String, MealCounts> templates;
  final String Function(String) labelFor;
  final String? Function(String, String) tagFor;
  final ValueChanged<String> onOpen;
  final String? selected;
  final String? defaultTemplate;
  final ValueChanged<String>? onMore;
  final bool shrinkWrap;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final entries = templates.entries.toList();
    return ListView.separated(
      shrinkWrap: shrinkWrap,
      padding: EdgeInsets.fromLTRB(16, 8, 16, bottom),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final entry = entries[index];
        final labels = <String>[];
        for (final count in entry.value.entries) {
          if (count.value <= 0) continue;
          final tag = defaultMealCounts.containsKey(count.key)
              ? tagFor(entry.key, count.key)
              : mealCustomTag(count.key);
          if (tag != null) labels.add('$tag ${count.value}');
        }
        return _MealTemplateCard(
          key: ValueKey(entry.key),
          name: labelFor(entry.key),
          labels: labels,
          selected: selected == entry.key,
          isDefault: defaultTemplate == entry.key,
          onMore: onMore == null ? null : () => onMore!(entry.key),
          onTap: () => onOpen(entry.key),
        );
      },
    );
  }
}

class _MealTemplateCard extends StatelessWidget {
  const _MealTemplateCard({
    super.key,
    required this.name,
    required this.labels,
    required this.selected,
    required this.isDefault,
    required this.onMore,
    required this.onTap,
  });

  final String name;
  final List<String> labels;
  final bool selected, isDefault;
  final VoidCallback? onMore;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final borderRadius = BorderRadius.circular(2);
    final titleStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
    );
    return Material(
      borderRadius: borderRadius,
      clipBehavior: Clip.antiAlias,
      color: colors.surface,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Semantics(
              button: true,
              selected: selected,
              child: InkWell(
                borderRadius: borderRadius,
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        spacing: 8,
                        children: [
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                text: name,
                                children: [
                                  if (isDefault)
                                    TextSpan(
                                      text: '  默认',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(color: colors.primary),
                                    ),
                                ],
                              ),
                              style: titleStyle,
                            ),
                          ),
                          if (selected)
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: colors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: const SizedBox.square(
                                dimension: 28,
                                child: Center(
                                  child: MenuIcon(
                                    Icons.check,
                                    size: 22,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (labels.isNotEmpty) ...[
                        SizedBox(height: onMore == null ? 12 : 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final label in labels) MenuTagPill(label),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (onMore != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 3, end: 4),
              child: SizedBox.square(
                dimension: 44,
                child: IconButton(
                  tooltip: '$name的更多操作',
                  padding: EdgeInsets.zero,
                  onPressed: onMore,
                  icon: MenuIcon(
                    Icons.more_horiz,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class MealTemplateTile extends StatelessWidget {
  const MealTemplateTile({
    super.key,
    required this.name,
    required this.onTap,
    required this.onManage,
    this.saveAction,
  });

  final String name;
  final VoidCallback onTap, onManage;
  final Widget? saveAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MenuFieldLabel(
          '配餐模板',
          minHeight: 44,
          bottomSpacing: 4,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ?saveAction,
              TextButton(
                onPressed: onManage,
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  alignment: AlignmentDirectional.centerEnd,
                  padding: const EdgeInsetsDirectional.only(end: 3.5),
                ),
                child: const Text('管理'),
              ),
            ],
          ),
        ),
        ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          tileColor: colors.onSurface.withValues(alpha: .06),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          minTileHeight: 48,
          title: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium,
          ),
          trailing: MenuIcon(
            Icons.expand_more,
            size: 20,
            color: colors.onSurfaceVariant,
          ),
          onTap: onTap,
        ),
      ],
    );
  }
}
