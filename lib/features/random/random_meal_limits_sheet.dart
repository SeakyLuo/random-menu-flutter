import 'package:flutter/material.dart';

import '../../core/menu_store.dart';
import '../../core/models.dart';
import '../../ui/menu_bottom_sheet.dart';
import '../../ui/widgets.dart';
import 'random_meal.dart';
import 'random_panels.dart';

typedef MealLimitDraft = ({
  Map<String, int?> overrides,
  ValueChanged<Map<String, int?>> onChanged,
});

Future<void> showMealLimitsSheet(
  BuildContext context, {
  required List<MealCourse> courses,
  required MealCounts counts,
  required Map<String, int?> inherited,
  required MealLimitDraft draft,
}) => showHomeSheet<void>(
  context,
  fitContent: true,
  child: _MealLimitsSheet(
    courses: courses,
    inherited: inherited,
    counts: counts,
    draft: draft,
  ),
);

Future<void> showDefaultMealLimitsSheet(BuildContext context) =>
    showHomeSheet<void>(
      context,
      fitContent: true,
      child: _MealLimitsSheet(
        courses: mealCoursesFor(MenuScope.of(context).data, null),
        inherited: defaultMealLimits,
      ),
    );

class _MealLimitsSheet extends StatefulWidget {
  const _MealLimitsSheet({
    required this.courses,
    required this.inherited,
    this.counts,
    this.draft,
  });

  final List<MealCourse> courses;
  final Map<String, int?> inherited;
  final MealCounts? counts;
  final MealLimitDraft? draft;

  @override
  State<_MealLimitsSheet> createState() => _MealLimitsSheetState();
}

class _MealLimitsSheetState extends State<_MealLimitsSheet> {
  late Map<String, int?>? _draftOverrides = widget.draft?.overrides;
  bool _saving = false;

  Future<void> _setLimit(String id, bool enabled) async {
    if (_saving) return;
    if (widget.draft case final draft?) {
      final overrides = _updated(_draftOverrides!, id, enabled);
      setState(() => _draftOverrides = overrides);
      draft.onChanged(overrides);
      return;
    }

    final store = MenuScope.of(context);
    setState(() => _saving = true);
    await performAction(
      context,
      () => store.update(MenuWriteScope.settings, (data) {
        data.mealDefaultLimits = _updated(data.mealDefaultLimits, id, enabled);
      }),
    );
    if (mounted) setState(() => _saving = false);
  }

  Map<String, int?> _updated(
    Map<String, int?> previous,
    String id,
    bool enabled,
  ) {
    final next = {...previous};
    if (enabled == (widget.inherited[id] != null)) {
      next.remove(id);
    } else {
      next[id] = enabled ? mealLimitEnabled : null;
    }
    return next;
  }

  Widget _limitRow(
    BuildContext context,
    MealCourse course,
    Map<String, int?> limits,
  ) {
    final id = course.id;
    final enabled = limits[id] != null;
    final colors = Theme.of(context).colorScheme;
    final counts = widget.counts;
    final label = counts == null ? '不超过计划道数' : '整桌最多 ${counts[id]} 道';
    return MergeSemantics(
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: _saving ? null : () => _setLimit(id, !enabled),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  course.label,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 14,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              Checkbox(
                value: enabled,
                onChanged: _saving ? null : (value) => _setLimit(id, value!),
                activeColor: colors.primary,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDefault = widget.draft == null;
    final limits = {
      ...widget.inherited,
      ...(_draftOverrides ?? MenuScope.of(context).data.mealDefaultLimits),
    };
    final courses = widget.courses;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const MenuSheetHandle(),
        HomeSheetHeader(isDefault ? '默认上限' : '配菜上限'),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  isDefault
                      ? '模板未单独设置时使用。勾选后，整桌带该标签的菜不超过计划的数量。'
                      : '一道菜可能有多个标签。勾选后，整桌带该标签的菜不超过计划的数量。',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (final (index, course) in courses.indexed) ...[
                if (index > 0) const Divider(height: 1),
                _limitRow(context, course, limits),
              ],
              if (courses.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: EmptyStateHint(
                    isDefault ? '暂无菜谱标签。' : '先在配餐里添加标签并设置道数。',
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
