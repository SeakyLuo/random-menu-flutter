import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../ui/menu_icon.dart';
import '../../ui/menu_tag.dart';
import '../../ui/widgets.dart';
import '../recipes/recipe_detail_page.dart';
import 'random_meal.dart';
import 'random_recipe_card.dart';

class RandomMealPreview extends StatelessWidget {
  const RandomMealPreview({
    super.key,
    required this.courses,
    required this.existing,
    required this.rolled,
    required this.missing,
    required this.alternatives,
    required this.replacementIds,
    required this.busy,
    required this.onSwap,
    this.onReroll,
  });

  final List<MealCourse> courses;
  final MealGroups existing;
  final MealGroups rolled;
  final Map<String, int> missing;
  final Map<String, List<Recipe>> alternatives;
  final Set<String> replacementIds;
  final bool busy;
  final VoidCallback? onReroll;
  final void Function(Recipe, List<Recipe>, {bool existing}) onSwap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final headings = theme.textTheme.titleSmall?.copyWith(color: muted);
    final newCount = rolled.values.fold(
      0,
      (total, group) => total + group.length,
    );
    final replacementCount = rolled.values
        .expand((group) => group)
        .where((recipe) => replacementIds.contains(recipe.id))
        .length;
    final pending = [
      if (newCount > replacementCount) '待加入 ${newCount - replacementCount} 道',
      if (replacementCount > 0) '待替换 $replacementCount 道',
    ];
    final shortages = [
      for (final course in courses)
        if (missing[course.id]! - rolled[course.id]!.length case final count
            when count > 0)
          '${course.label} $count 道',
    ];

    final showPending =
        pending.isNotEmpty || shortages.isNotEmpty || onReroll != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showPending)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    pending.isNotEmpty ? pending.join(' · ') : '本次没有抽到菜',
                    style: headings,
                  ),
                ),
                if (onReroll != null)
                  IconButton(
                    tooltip: '重抽本次新增',
                    style: IconButton.styleFrom(
                      fixedSize: const Size.square(40),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: busy ? null : onReroll,
                    icon: MenuIcon(Icons.restart_alt, size: 20, color: muted),
                  ),
              ],
            ),
          ),
        for (final course in courses)
          for (final recipe in rolled[course.id]!)
            _recipeRow(
              context,
              recipe,
              course.label,
              onReplace: alternatives[recipe.id]!.isEmpty
                  ? null
                  : () => onSwap(recipe, alternatives[recipe.id]!),
            ),
        if (replacementCount < replacementIds.length)
          const EmptyStateHint('有换菜结果已不可用，请调整搭配后重新抽取。'),
        if (shortages.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: EmptyStateHint('还缺 ${shortages.join(' · ')}'),
          ),
        if (existing.values.any((group) => group.isNotEmpty)) ...[
          if (showPending || replacementCount < replacementIds.length)
            Divider(
              height: 20,
              color: theme.colorScheme.outlineVariant.withValues(alpha: .6),
            ),
          Text('已在菜单', style: headings),
          const SizedBox(height: 4),
          for (final course in courses)
            for (final recipe in existing[course.id]!)
              _recipeRow(
                context,
                recipe,
                course.label,
                onReplace: alternatives[recipe.id]!.isEmpty
                    ? null
                    : () => onSwap(
                        recipe,
                        alternatives[recipe.id]!,
                        existing: true,
                      ),
              ),
        ],
      ],
    );
  }

  Widget _recipeRow(
    BuildContext context,
    Recipe recipe,
    String label, {
    VoidCallback? onReplace,
  }) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return ListTile(
      key: ValueKey(recipe.id),
      contentPadding: EdgeInsets.zero,
      minTileHeight: 64,
      horizontalTitleGap: 12,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox.square(
          dimension: 56,
          child: RecipeCover(recipe: recipe, placeholderIconSize: 20),
        ),
      ),
      title: Text(recipe.name),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: MenuTag(label),
        ),
      ),
      onTap: busy ? null : () => showRecipeDetail(context, recipe.id),
      trailing: onReplace == null
          ? null
          : IconButton(
              tooltip: '换掉${recipe.name}',
              onPressed: busy ? null : onReplace,
              icon: MenuIcon(Icons.casino_outlined, size: 20, color: muted),
            ),
    );
  }
}
