import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/menu_store.dart';
import '../../core/models.dart';
import '../../ui/menu_icon.dart';
import '../../ui/tag_selection_page.dart';
import '../../ui/widgets.dart';
import 'random_meal.dart';
import 'random_meal_count_stepper.dart';
import 'random_meal_limits_sheet.dart';
import 'random_meal_preview.dart';
import 'random_meal_setup_fields.dart';
import 'random_meal_template_management.dart';
import 'random_meal_template_sheet.dart';
import 'random_panels.dart';

enum _MealStage { setup, preview, saving, savingSetup }

class RandomMealSheet extends StatefulWidget {
  const RandomMealSheet({
    super.key,
    required this.matches,
    required this.onFilter,
    required this.onMenu,
    required this.onOpenRecipes,
  });

  final bool Function(Recipe) matches;
  final Future<bool> Function() onFilter;
  final VoidCallback onMenu, onOpenRecipes;

  @override
  State<RandomMealSheet> createState() => _RandomMealSheetState();
}

class _RandomMealSheetState extends State<RandomMealSheet> {
  final _random = Random();
  late final _planOnOpen = mealPlanFor(MenuScope.of(context).data);
  late MealCounts _counts = _planOnOpen.counts;
  late MealCounts _templateBaseline = _planOnOpen.counts;
  late Map<String, int?> _limitOverrides = _planOnOpen.limitOverrides;
  late Map<String, int?> _limitBaseline = _planOnOpen.limitOverrides;
  late String? _template = _planOnOpen.template;
  late _MealStage _stage = _MealStage.setup;
  Set<String> _previewIds = {};
  final _replacements = <String, String>{};
  bool _updatingTemplate = false;

  bool get _saving =>
      _updatingTemplate ||
      _stage == _MealStage.saving ||
      _stage == _MealStage.savingSetup;

  void _showSetup() => setState(() {
    _previewIds = {};
    _replacements.clear();
    _stage = _MealStage.setup;
  });

  String get _templateName => _template ?? homeMealTemplateName;

  Future<void> _chooseTemplate(Map<String, MealCounts> savedTemplates) async {
    final templates = {
      homeMealTemplateName: defaultMealCounts,
      ...savedTemplates,
    };
    final name = await showMealTemplateSheet(
      context,
      templates: templates,
      tagFor: MenuScope.of(context).data.mealCourseTagFor,
      selected: _templateName,
      labelFor: MenuScope.of(context).data.mealTemplateLabel,
    );
    if (!mounted || name == null) return;
    setState(() {
      _template = name;
      _counts = mealCountsWithDefaults(templates[name]!);
      _templateBaseline = _counts;
      _limitOverrides = _limitBaseline = const {};
    });
  }

  Future<void> _updateTemplate(String name, List<MealCourse> courses) async {
    if (_saving) return;
    final store = MenuScope.of(context);
    final setup = _counts;
    final counts = {for (final course in courses) course.id: setup[course.id]!};
    final limitOverrides = _limitOverrides;
    setState(() => _updatingTemplate = true);
    final saved = await performAction(
      context,
      () => store.update(MenuWriteScope.settings, (draft) {
        if (name != homeMealTemplateName &&
            !draft.mealTemplates.containsKey(name)) {
          throw StateError('The meal template was deleted.');
        }
        draft.mealTemplates[name] = counts;
        final inherited = draft.effectiveMealDefaultLimits;
        final limits = {...?draft.mealTemplateLimits[name]};
        for (final entry in limitOverrides.entries) {
          if ((entry.value != null) == (inherited[entry.key] != null)) {
            limits.remove(entry.key);
          } else {
            limits[entry.key] = entry.value;
          }
        }
        draft.mealTemplateLimits = {
          for (final entry in draft.mealTemplateLimits.entries)
            if (entry.key != name) entry.key: entry.value,
          if (limits.isNotEmpty) name: limits,
        };
      }),
      success: '模板已更新',
    );
    if (mounted) {
      setState(() {
        _updatingTemplate = false;
        if (saved) {
          _templateBaseline = setup;
          _limitOverrides = _limitBaseline = const {};
        }
      });
    }
  }

  Widget _templateSaveButton(List<MealCourse> courses) => TextButton(
    style: TextButton.styleFrom(
      minimumSize: const Size(44, 44),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 8),
    ),
    onPressed: _saving ? null : () => _updateTemplate(_templateName, courses),
    child: _updatingTemplate
        ? const SizedBox.square(
            dimension: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Text('保存'),
  );

  Future<void> _manageTemplates() => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => MealTemplateManagementPage(
        onChanged: (previousKey, nextKey) {
          if (mounted && _templateName == previousKey) {
            setState(() => _template = nextKey);
          }
        },
      ),
    ),
  );

  Future<void> _openLimits(List<MealCourse> active) => showMealLimitsSheet(
    context,
    courses: active,
    counts: _counts,
    inherited: MenuScope.of(context).data.effectiveMealLimits(_templateName),
    draft: (
      overrides: _limitOverrides,
      onChanged: (overrides) {
        if (mounted) setState(() => _limitOverrides = overrides);
      },
    ),
  );

  Future<void> _addTags(List<MealCourse> choices) async {
    if (choices.isEmpty) {
      widget.onOpenRecipes();
      return;
    }
    final available = [
      for (final course in choices)
        if ((_counts[course.id] ?? 0) == 0) course,
    ];
    if (available.isEmpty) {
      showToast(context, '没有其他菜谱标签可添加');
      return;
    }
    final tags = await showTagSelectionSheet(
      context,
      selected: const [],
      choices: available.map((course) => course.label).toList()..sort(),
      limit: available.length,
      label: '配餐标签',
    );
    if (!mounted || tags == null || tags.isEmpty) return;
    final chosen = tags.toSet();
    setState(() {
      _counts = {
        ..._counts,
        for (final course in available)
          if (chosen.contains(course.label)) course.id: 1,
      };
    });
  }

  void _roll(MealOptions options, Set<String> previous) {
    final rolled = options.roll(
      _random,
      previous,
      _replacements.values.toSet(),
    );
    setState(() {
      _previewIds = _ids(rolled.preview);
      _stage = _MealStage.preview;
    });
  }

  void _swap(
    Recipe recipe,
    List<Recipe> alternatives, {
    bool existing = false,
  }) {
    final replacement = alternatives[_random.nextInt(alternatives.length)];
    setState(() {
      if (existing) {
        _replacements[recipe.id] = replacement.id;
      } else {
        _replacements.updateAll(
          (_, id) => id == recipe.id ? replacement.id : id,
        );
      }
      _previewIds = {..._previewIds}
        ..remove(recipe.id)
        ..add(replacement.id);
    });
  }

  Future<void> _save(Set<String> ids, List<MealCourse> courses) async {
    final counts = {
      for (final course in courses) course.id: _counts[course.id]!,
    };
    final store = MenuScope.of(context);
    final currentMeal = (
      template: _templateName,
      counts: counts,
      limitOverrides: _limitOverrides,
    );
    final previousStage = _stage;
    final replacements = {..._replacements};
    setState(() {
      _stage = previousStage == _MealStage.setup
          ? _MealStage.savingSetup
          : _MealStage.saving;
    });
    final saved = await performAction(
      context,
      () {
        return store.update(MenuWriteScope.settings, (draft) {
          final current = MealOptions(
            draft,
            widget.matches,
            counts,
            templateName: currentMeal.template,
            limitOverrides: currentMeal.limitOverrides,
            replacing: replacements.keys.toSet(),
          ).preview(ids);
          if (!draft.selectedMenu.toSet().containsAll(replacements.keys) ||
              !ids.containsAll(replacements.values) ||
              !_ids(current.preview).containsAll(ids)) {
            throw StateError('The meal preview changed before saving.');
          }
          final replacementIds = replacements.values.toSet();
          draft.selectedMenu = [
            for (final id in draft.selectedMenu) replacements[id] ?? id,
            ...ids.where((id) => !replacementIds.contains(id)),
          ];
          draft.currentMeal = currentMeal;
        });
      },
      success: replacements.isNotEmpty
          ? '菜单已更新'
          : ids.isEmpty
          ? null
          : '已加入 ${ids.length} 道菜',
    );
    if (!mounted) return;
    if (saved && ModalRoute.of(context)!.isCurrent) {
      widget.onMenu();
    } else {
      setState(() => _stage = previousStage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = MenuScope.of(context).data;
    final colors = Theme.of(context).colorScheme;
    final options = MealOptions(
      data,
      widget.matches,
      _counts,
      templateName: _templateName,
      limitOverrides: _limitOverrides,
      replacing: _replacements.keys.toSet(),
    );
    final courses = options.courses;
    final hasPreview =
        _stage == _MealStage.preview || _stage == _MealStage.saving;
    final (existing: existing, preview: preview) = options.preview(
      hasPreview ? _previewIds : {},
    );
    final selected = _ids(preview);
    final plannedCount = courses.fold(
      0,
      (sum, course) => sum + _counts[course.id]!,
    );
    final isZero = plannedCount == 0;
    final savedCounts = data.mealTemplates[_templateName] ?? defaultMealCounts;
    final templateLimits = data.effectiveMealLimits(_templateName);
    final currentLimits = {...templateLimits, ..._limitOverrides};
    final baselineLimits = {...templateLimits, ..._limitBaseline};
    bool differsFrom(MealCounts counts, Map<String, int?> limits) =>
        options.selectableCourses.any(
          (course) =>
              (_counts[course.id] ?? 0) != (counts[course.id] ?? 0) ||
              (currentLimits[course.id] != null) != (limits[course.id] != null),
        );
    final modified =
        differsFrom(_templateBaseline, baselineLimits) &&
        differsFrom(savedCounts, templateLimits);
    final active = courses.where((course) => _counts[course.id]! > 0).toList();
    final missing = {
      for (final course in courses)
        course.id: _counts[course.id]! - existing[course.id]!.length,
    };
    final menuMeetsCounts =
        !isZero && missing.values.every((count) => count == 0);
    final canRoll =
        !hasPreview && !isZero && !menuMeetsCounts && options.canRoll;
    final alternatives = {
      if (hasPreview || menuMeetsCounts)
        for (final entry in existing.entries)
          for (final recipe in entry.value)
            recipe.id: options.alternatives(
              entry.key,
              recipe,
              selected,
              replacingExisting: true,
            ),
      for (final entry in preview.entries)
        for (final recipe in entry.value)
          recipe.id: options.alternatives(entry.key, recipe, selected),
    };
    final replacementIds = _replacements.values.toSet();
    final canReroll = hasPreview && options.canReroll(selected, replacementIds);
    final canSwapExisting = alternatives.values.any(
      (recipes) => recipes.isNotEmpty,
    );
    final canConfirm =
        selected.containsAll(replacementIds) &&
        (selected.isNotEmpty || menuMeetsCounts);
    final isPartial =
        hasPreview && selected.length < missing.values.fold(0, (a, b) => a + b);

    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 240);
    final setupMessage = isZero
        ? '至少选择一道菜。'
        : !canRoll && !menuMeetsCounts
        ? data.recipes.isEmpty
              ? '还没有可用于配餐的菜谱。'
              : '当前没有符合搭配的菜谱。'
        : null;

    final confirm = FilledButton(
      onPressed: _saving
          ? null
          : hasPreview
          ? canConfirm
                ? () => _save(selected, courses)
                : null
          : menuMeetsCounts && !canSwapExisting
          ? () => _save({}, courses)
          : canRoll || menuMeetsCounts
          ? () => _roll(options, selected)
          : null,
      child: Text(switch (_stage) {
        _MealStage.setup =>
          menuMeetsCounts && !canSwapExisting ? '查看菜单' : '下一步',
        _MealStage.preview when _replacements.isNotEmpty => '确认更新菜单',
        _MealStage.preview when menuMeetsCounts => '查看菜单',
        _MealStage.preview =>
          isPartial && selected.isNotEmpty
              ? '确认加入 ${selected.length} 道菜'
              : '确认加入菜单',
        _MealStage.saving => _replacements.isEmpty ? '正在保存…' : '正在更新…',
        _MealStage.savingSetup => '正在保存…',
      }, textAlign: TextAlign.center),
    );

    final goBack = hasPreview ? _showSetup : widget.onMenu;
    final setupTitle = data.selectedMenu.isEmpty ? '开始配餐' : '继续配餐';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) goBack();
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IgnorePointer(
            ignoring: _saving,
            child: HomeSheetHeader(
              hasPreview ? '配餐预览' : setupTitle,
              showClose: hasPreview,
              action: hasPreview
                  ? null
                  : IconButton(
                      tooltip: '关闭',
                      onPressed: () => Navigator.pop(context),
                      style: IconButton.styleFrom(
                        alignment: AlignmentDirectional.centerEnd,
                        padding: const EdgeInsetsDirectional.only(end: 5),
                      ),
                      icon: const MenuIcon(Icons.close),
                    ),
            ),
          ),
          Flexible(
            child: AnimatedSize(
              duration: motion,
              alignment: Alignment.topCenter,
              curve: Curves.easeOutCubic,
              child: ClipRect(
                child: AnimatedSwitcher(
                  duration: motion,
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      for (final child in previous)
                        Positioned.fill(
                          child: ExcludeSemantics(
                            child: IgnorePointer(child: child),
                          ),
                        ),
                      ?current,
                    ],
                  ),
                  transitionBuilder: (child, animation) => SlideTransition(
                    position: animation.drive(
                      Tween(
                        begin: Offset(
                          child.key == const ValueKey(true) ? 1 : -1,
                          0,
                        ),
                        end: Offset.zero,
                      ),
                    ),
                    child: AnimatedBuilder(
                      animation: animation,
                      child: child,
                      builder: (context, child) => IgnorePointer(
                        ignoring: _saving || !animation.isCompleted,
                        child: ExcludeSemantics(
                          excluding: !animation.isCompleted,
                          child: child,
                        ),
                      ),
                    ),
                  ),
                  child: ListView(
                    key: ValueKey(hasPreview),
                    shrinkWrap: true,
                    primary: false,
                    padding: EdgeInsetsDirectional.only(
                      start: 16,
                      end: hasPreview ? 16 : 16 - MealCountStepper.capInset,
                      bottom: 12,
                    ),
                    children: [
                      if (hasPreview)
                        RandomMealPreview(
                          courses: courses,
                          existing: existing,
                          rolled: preview,
                          missing: missing,
                          alternatives: alternatives,
                          replacementIds: replacementIds,
                          busy: _saving,
                          onSwap: _swap,
                          onReroll: canReroll
                              ? () => _roll(options, selected)
                              : null,
                        )
                      else ...[
                        Padding(
                          padding: EdgeInsetsDirectional.only(
                            end: MealCountStepper.capInset,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              MealTemplateTile(
                                name: data.mealTemplateLabel(_templateName),
                                onManage: _manageTemplates,
                                saveAction:
                                    _updatingTemplate || (modified && !isZero)
                                    ? _templateSaveButton(courses)
                                    : null,
                                onTap: () =>
                                    _chooseTemplate(data.mealTemplates),
                              ),
                              const SizedBox(height: 16),
                              MealCourseSectionHeader(
                                onAdd: _saving
                                    ? null
                                    : () => _addTags(options.selectableCourses),
                              ),
                            ],
                          ),
                        ),
                        for (final (index, course) in active.indexed) ...[
                          if (index > 0)
                            Padding(
                              padding: EdgeInsetsDirectional.only(
                                end: MealCountStepper.capInset,
                              ),
                              child: Divider(
                                height: 1,
                                color: colors.outlineVariant.withValues(
                                  alpha: .5,
                                ),
                              ),
                            ),
                          Dismissible(
                            key: ValueKey(course.id),
                            direction: DismissDirection.endToStart,
                            onDismissed: (_) => _setCount(course, 0),
                            background: Container(
                              alignment: AlignmentDirectional.centerEnd,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              decoration: BoxDecoration(
                                color: colors.errorContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: MenuIcon(
                                Icons.delete_outline,
                                color: colors.onErrorContainer,
                              ),
                            ),
                            child: Material(
                              color: colors.surface,
                              child: _countRow(course),
                            ),
                          ),
                        ],
                        Padding(
                          padding: EdgeInsetsDirectional.only(
                            top: 8,
                            end: MealCountStepper.capInset,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              MealCourseTotal(plannedCount),
                              const SizedBox(height: 24),
                              MealLimitsField(
                                active: active,
                                counts: _counts,
                                limitedIds: {
                                  for (final entry in currentLimits.entries)
                                    if (entry.value != null) entry.key,
                                },
                                onTap: _saving || active.isEmpty
                                    ? null
                                    : () => _openLimits(active),
                                onDefaultsTap: _saving
                                    ? null
                                    : () => showDefaultMealLimitsSheet(context),
                              ),
                            ],
                          ),
                        ),
                        if (setupMessage != null)
                          Padding(
                            padding: EdgeInsetsDirectional.only(
                              top: 8,
                              end: MealCountStepper.capInset,
                            ),
                            child: EmptyStateHint(setupMessage),
                          ),
                        if (!isZero &&
                            !canRoll &&
                            !menuMeetsCounts &&
                            data.recipes.isNotEmpty)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: () async {
                                final changed = await widget.onFilter();
                                if (mounted && changed) setState(() {});
                              },
                              child: const Text('调整筛选'),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              spacing: 10,
              children: [
                if (hasPreview)
                  IconButton(
                    tooltip: '上一步',
                    style: IconButton.styleFrom(
                      fixedSize: const Size.square(48),
                    ),
                    onPressed: _saving ? null : _showSetup,
                    icon: RotatedBox(
                      quarterTurns: 2,
                      child: MenuIcon(
                        Icons.chevron_right,
                        size: 22,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                Expanded(child: confirm),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _countRow(MealCourse course) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      spacing: 12,
      children: [
        Expanded(
          child: Text(
            course.label,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        MealCountStepper(
          label: course.label,
          count: _counts[course.id]!,
          onChanged: (count) => _setCount(course, count),
        ),
      ],
    ),
  );

  void _setCount(MealCourse course, int count) => setState(() {
    _counts = {..._counts, course.id: count};
  });
}

Set<String> _ids(MealGroups groups) =>
    groups.values.expand((group) => group).map((recipe) => recipe.id).toSet();
