import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../ui/menu_field_label.dart';
import '../../ui/menu_icon.dart';
import 'random_meal.dart';

class MealCourseSectionHeader extends StatelessWidget {
  const MealCourseSectionHeader({super.key, required this.onAdd});

  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      Expanded(
        child: Semantics(
          header: true,
          child: Text(
            '配菜类型',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ),
      TextButton.icon(
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 44),
          padding: const EdgeInsetsDirectional.only(start: 8),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: onAdd,
        icon: const MenuIcon(Icons.add, size: 18),
        label: const Text('添加'),
      ),
    ],
  );
}

class MealCourseTotal extends StatelessWidget {
  const MealCourseTotal(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      '合计 $count 道',
      textAlign: TextAlign.end,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class MealLimitsField extends StatelessWidget {
  const MealLimitsField({
    super.key,
    required this.active,
    required this.counts,
    required this.limitedIds,
    required this.onTap,
    required this.onDefaultsTap,
  });

  final List<MealCourse> active;
  final MealCounts counts;
  final Set<String> limitedIds;
  final VoidCallback? onTap;
  final VoidCallback? onDefaultsTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final rules = [
      for (final course in active)
        if (limitedIds.contains(course.id))
          '${course.label}不超过 ${counts[course.id]} 道',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MenuFieldLabel(
          '配菜上限',
          minHeight: 44,
          bottomSpacing: 4,
          trailing: TextButton(
            onPressed: onDefaultsTap,
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 44),
              padding: const EdgeInsetsDirectional.only(start: 8),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('默认上限'),
          ),
        ),
        InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: InputDecorator(
            decoration: const InputDecoration(),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text(
                    active.isEmpty
                        ? '添加标签后可设置'
                        : rules.isEmpty
                        ? '未开启配菜上限'
                        : '严格要求${rules.join('、')}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: rules.isEmpty ? muted : null,
                    ),
                  ),
                ),
                if (onTap != null)
                  MenuIcon(Icons.chevron_right, size: 18, color: muted),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
