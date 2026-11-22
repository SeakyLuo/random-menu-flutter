import 'package:flutter/material.dart';

import '../../core/menu_store.dart';
import '../../core/models.dart';
import '../../ui/library_layout.dart';
import '../../ui/library_widgets.dart';
import '../../ui/menu_action_sheet.dart';
import '../../ui/menu_field_label.dart';
import '../../ui/menu_icon.dart';
import '../../ui/tag_selection_page.dart';
import '../../ui/widgets.dart';
import 'random_meal.dart';
import 'random_meal_count_stepper.dart';
import 'random_meal_limits_sheet.dart';
import 'random_meal_setup_fields.dart';
import 'random_meal_template_sheet.dart';

enum _TemplateAction { edit, copy, delete }

class MealTemplateManagementPage extends StatelessWidget {
  const MealTemplateManagementPage({super.key, this.onChanged});

  final void Function(String previousKey, String nextKey)? onChanged;

  Future<void> _showActions(
    BuildContext context,
    String key, {
    required VoidCallback onEdit,
    required VoidCallback onCopy,
  }) async {
    final store = MenuScope.of(context);
    final name = store.data.mealTemplateLabel(key);
    final action = await showMenuActionSheet<_TemplateAction>(
      context: context,
      title: name,
      actions: (sheetContext) => [
        MenuSheetAction(
          icon: Icons.edit_outlined,
          label: '编辑模板',
          onTap: () => Navigator.pop(sheetContext, _TemplateAction.edit),
        ),
        MenuSheetAction(
          icon: Icons.content_copy,
          label: '复制模板',
          onTap: () => Navigator.pop(sheetContext, _TemplateAction.copy),
        ),
        if (key != homeMealTemplateName)
          MenuSheetAction(
            icon: Icons.delete_outline,
            label: '删除模板',
            destructive: true,
            onTap: () => Navigator.pop(sheetContext, _TemplateAction.delete),
          ),
      ],
    );
    if (!context.mounted) return;
    switch (action) {
      case _TemplateAction.edit:
        onEdit();
      case _TemplateAction.copy:
        onCopy();
      case _TemplateAction.delete:
        await _deleteTemplate(context, store, key, name);
      case null:
        break;
    }
  }

  Future<void> _deleteTemplate(
    BuildContext context,
    MenuStore store,
    String key,
    String name,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: '删除模板「$name」？',
      message: '本次配餐的数量会保留。',
    );
    if (!context.mounted || !confirmed) return;
    final saved = await performAction(
      context,
      () => store.update(MenuWriteScope.settings, (draft) {
        draft.mealTemplates = {...draft.mealTemplates}..remove(key);
        draft.mealTemplateCourseTags = {...draft.mealTemplateCourseTags}
          ..remove(key);
        draft.mealTemplateLimits = {...draft.mealTemplateLimits}..remove(key);
        if (draft.defaultMealTemplate == key) {
          draft.defaultMealTemplate = null;
        }
        if (draft.currentMeal case final meal? when meal.template == key) {
          draft.currentMeal = (
            template: draft.preferredMealTemplate,
            counts: meal.counts,
            limitOverrides: meal.limitOverrides,
          );
        }
      }),
      success: '模板已删除',
    );
    if (saved && context.mounted) {
      onChanged?.call(key, store.data.preferredMealTemplate);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = MenuScope.of(context).data;
    final templates = {
      homeMealTemplateName: defaultMealCounts,
      ...data.mealTemplates,
    };
    void openEditor({String? key, String? copyFrom}) =>
        Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => _MealTemplateEditorPage(
              templateKey: key,
              copyFrom: copyFrom,
              name: key == null ? '' : data.mealTemplateLabel(key),
              onChanged: onChanged,
            ),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('配餐模板管理')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: LibraryLayout.maxWidth),
          child: Stack(
            fit: StackFit.expand,
            children: [
              MealTemplateList(
                templates: templates,
                labelFor: data.mealTemplateLabel,
                tagFor: data.mealCourseTagFor,
                defaultTemplate: data.defaultMealTemplate,
                bottom: 96 + MediaQuery.viewPaddingOf(context).bottom,
                onOpen: (key) => openEditor(key: key),
                onMore: (key) => _showActions(
                  context,
                  key,
                  onEdit: () => openEditor(key: key),
                  onCopy: () => openEditor(copyFrom: key),
                ),
              ),
              LibraryFab(label: '添加配餐模板', bottom: 20, onPressed: openEditor),
            ],
          ),
        ),
      ),
    );
  }
}

class _MealTemplateEditorPage extends StatefulWidget {
  const _MealTemplateEditorPage({
    required this.templateKey,
    required this.name,
    required this.onChanged,
    this.copyFrom,
  });

  final String? templateKey;
  final String? copyFrom;
  final String name;
  final void Function(String previousKey, String nextKey)? onChanged;

  @override
  State<_MealTemplateEditorPage> createState() =>
      _MealTemplateEditorPageState();
}

class _MealTemplateEditorPageState extends State<_MealTemplateEditorPage> {
  static const _roleLabels = {
    'meat': '荤菜',
    'vegetable': '素菜',
    'soup': '汤',
    'staple': '主食',
    'dessert': '甜品',
    'fruit': '水果',
  };

  late final _name = TextEditingController(text: widget.name);
  late final _initial = MenuScope.of(context).data;
  String? get _sourceKey => widget.copyFrom ?? widget.templateKey;
  late final _counts = mealCountsWithDefaults(
    _initial.mealTemplates[_sourceKey] ?? defaultMealCounts,
  );
  late final _tags = {...?_initial.mealTemplateCourseTags[_sourceKey]};
  late final _limits = {...?_initial.mealTemplateLimits[_sourceKey]};

  bool _busy = false;
  bool? _defaultOverride;
  bool get _isNew => widget.templateKey == null;
  bool get _isHome => widget.templateKey == homeMealTemplateName;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool _nameTaken(MenuData data, String name) =>
      data.mealTemplates.keys.any(
        (key) => key != widget.templateKey && key == name,
      ) ||
      (!_isHome &&
          (name == data.homeMealTemplateLabel || name == homeMealTemplateName));

  String? _tagFor(String id) => !_roleLabels.containsKey(id)
      ? mealCustomTag(id)
      : _tags.containsKey(id)
      ? _tags[id]
      : _initial.mealCourseTags![id]!.firstOrNull;

  Future<void> _chooseTag(String id) async {
    FocusScope.of(context).unfocus();
    final unavailable = {
      for (final role in _roleLabels.keys)
        if (role != id) ?_tagFor(role),
      for (final key in {..._counts.keys, ..._limits.keys})
        if (!_roleLabels.containsKey(key)) mealCustomTag(key),
    };
    final selected = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        builder: (_) => TagSelectionPage(
          selected: [?_tagFor(id)],
          choices: mealRecipeTags(
            MenuScope.of(context).data,
          ).where((tag) => !unavailable.contains(tag)).toList(),
          limit: 1,
          allowCreate: false,
          label: '${_roleLabels[id]}标签',
        ),
      ),
    );
    if (!mounted || selected == null) return;
    final tag = selected.firstOrNull;
    setState(() {
      if (tag == _initial.mealCourseTags![id]!.firstOrNull) {
        _tags.remove(id);
      } else {
        _tags[id] = tag;
      }
      if (tag == null) _counts[id] = 0;
    });
  }

  Future<void> _openLimits(List<MealCourse> courses) {
    FocusScope.of(context).unfocus();
    return showMealLimitsSheet(
      context,
      courses: courses,
      counts: _counts,
      inherited: MenuScope.of(context).data.effectiveMealDefaultLimits,
      draft: (
        overrides: {..._limits},
        onChanged: (limits) {
          if (!mounted) return;
          setState(() {
            _limits
              ..clear()
              ..addAll(limits);
            _counts.removeWhere(
              (id, value) =>
                  !defaultMealCounts.containsKey(id) &&
                  value == 0 &&
                  !limits.containsKey(id),
            );
          });
        },
      ),
    );
  }

  Future<void> _addCourse() async {
    FocusScope.of(context).unfocus();
    final idsByTag = {
      for (final tag in mealRecipeTags(MenuScope.of(context).data))
        tag: mealTagKey(tag),
      for (final id in _roleLabels.keys) ?_tagFor(id): id,
    };
    final choices = [
      for (final entry in idsByTag.entries)
        if ((_counts[entry.value] ?? 0) == 0) entry.key,
    ]..sort();
    if (choices.isEmpty) {
      showToast(context, '没有其他菜谱标签可添加');
      return;
    }
    final selected = await showTagSelectionSheet(
      context,
      selected: const [],
      choices: choices,
      limit: choices.length,
      label: '配餐标签',
    );
    if (!mounted || selected == null || selected.isEmpty) return;
    setState(() {
      for (final tag in selected) {
        _counts[idsByTag[tag]!] = 1;
      }
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      showToast(context, '请填写模板名称');
      return;
    }
    if (RegExp('[,，、]').hasMatch(name)) {
      showToast(context, '模板名称不能包含逗号或顿号');
      return;
    }
    final store = MenuScope.of(context);
    if (_nameTaken(store.data, name)) {
      showToast(context, '该模板名称已存在');
      return;
    }
    if (!_counts.entries.any(
      (entry) => entry.value > 0 && _tagFor(entry.key) != null,
    )) {
      showToast(context, '请至少设置一道菜');
      return;
    }
    final previousKey = widget.templateKey;
    final nextKey = _isHome ? homeMealTemplateName : name;
    final counts = {..._counts};
    final tags = {..._tags};
    final limits = {..._limits};
    await _commit(
      store,
      (draft) {
        if (_nameTaken(draft, name)) {
          throw StateError('The meal template name is already in use.');
        }
        if (_isHome) {
          draft.homeMealTemplateLabel = name;
        } else if (previousKey != null &&
            !draft.mealTemplates.containsKey(previousKey)) {
          throw StateError('The meal template was deleted.');
        }
        draft.mealTemplates = {
          for (final entry in draft.mealTemplates.entries)
            (entry.key == previousKey ? nextKey : entry.key):
                entry.key == previousKey ? counts : entry.value,
          if (!draft.mealTemplates.containsKey(previousKey)) nextKey: counts,
        };
        draft.mealTemplateLimits = {...draft.mealTemplateLimits}
          ..remove(previousKey);
        if (limits.isNotEmpty) draft.mealTemplateLimits[nextKey] = limits;
        draft.mealTemplateCourseTags = {...draft.mealTemplateCourseTags}
          ..remove(previousKey);
        if (tags.isNotEmpty) draft.mealTemplateCourseTags[nextKey] = tags;
        if (_defaultOverride == true) {
          draft.defaultMealTemplate = nextKey;
        } else if (previousKey != null &&
            draft.defaultMealTemplate == previousKey) {
          draft.defaultMealTemplate = _defaultOverride == false
              ? null
              : nextKey;
        }
        if (draft.currentMeal case final meal?
            when meal.template == previousKey && previousKey != nextKey) {
          draft.currentMeal = (
            template: nextKey,
            counts: meal.counts,
            limitOverrides: meal.limitOverrides,
          );
        }
      },
      nextKey: nextKey,
      success: '模板已保存',
    );
  }

  Future<void> _commit(
    MenuStore store,
    void Function(MenuData) edit, {
    required String nextKey,
    required String success,
  }) async {
    setState(() => _busy = true);
    final saved = await performAction(
      context,
      () => store.update(MenuWriteScope.settings, edit),
      success: success,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!saved) return;
    if (widget.templateKey case final previousKey?) {
      widget.onChanged?.call(previousKey, nextKey);
    }
    Navigator.pop(context);
  }

  Widget _courseRow(MealCourse course) {
    final (:id, :label) = course;
    final isDefault = _roleLabels.containsKey(id);
    final title = Text(label, style: Theme.of(context).textTheme.bodyMedium);
    final changeTag = _busy ? null : () => _chooseTag(id);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: !isDefault
                ? title
                : Semantics(
                    button: true,
                    enabled: !_busy,
                    label: '更换标签，当前：$label',
                    excludeSemantics: true,
                    onTap: changeTag,
                    child: InkWell(
                      onTap: changeTag,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: title,
                        ),
                      ),
                    ),
                  ),
          ),
          MealCountStepper(
            label: label,
            count: _counts[id]!,
            onChanged: _busy
                ? null
                : (count) => setState(() {
                    if (!isDefault && count == 0 && !_limits.containsKey(id)) {
                      _counts.remove(id);
                    } else {
                      _counts[id] = count;
                    }
                  }),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final data = MenuScope.of(context).data;
    final defaultTemplate = data.defaultMealTemplate;
    final isDefault =
        _defaultOverride ?? (widget.templateKey == defaultTemplate);
    final setDefault = _busy
        ? null
        : (bool? value) => setState(() => _defaultOverride = value);
    final courses = {..._roleLabels.keys, ..._counts.keys, ..._limits.keys};
    final active = [
      for (final id in courses)
        if ((_counts[id] ?? 0) > 0)
          if (_tagFor(id) case final label?) (id: id, label: label),
    ];
    final total = active.fold(0, (sum, course) => sum + _counts[course.id]!);
    final effectiveLimits = {...data.effectiveMealDefaultLimits, ..._limits};
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        backgroundColor: colors.surface,
        appBar: AppBar(
          leading: IconButton(
            tooltip: '返回',
            onPressed: _busy ? null : () => Navigator.maybePop(context),
            icon: const MenuIcon(Icons.arrow_back),
          ),
          title: MenuScrollTitle(
            child: Text(
              widget.copyFrom != null
                  ? '复制配餐模板'
                  : _isNew
                  ? '添加配餐模板'
                  : '编辑配餐模板',
            ),
          ),
        ),
        bottomNavigationBar: FixedPageActions(
          maxWidth: 560,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          children: [
            Expanded(
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    if (_busy)
                      const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    const Flexible(
                      child: Text('保存模板', style: TextStyle(fontSize: 15)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        body: AbsorbPointer(
          absorbing: _busy,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                primary: true,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                children: [
                  MenuFieldLabel(
                    '模板名称',
                    isRequired: true,
                    minHeight: 44,
                    bottomSpacing: 4,
                    trailing: _isNew
                        ? null
                        : MergeSemantics(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: setDefault == null
                                  ? null
                                  : () => setDefault(!isDefault),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 44,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Checkbox(
                                      value: isDefault,
                                      onChanged: setDefault,
                                      activeColor: colors.primary,
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    const Text(
                                      '默认',
                                      style: TextStyle(fontSize: 13),
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                ),
                              ),
                            ),
                          ),
                  ),
                  TextField(
                    controller: _name,
                    style: const TextStyle(fontSize: 15),
                    readOnly: _busy,
                    maxLength: 20,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      hintText: '例如：一荤两素',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 24),
                  MealCourseSectionHeader(onAdd: _busy ? null : _addCourse),
                  for (final (index, course) in active.indexed) ...[
                    if (index > 0)
                      Divider(
                        height: 1,
                        color: colors.outlineVariant.withValues(alpha: .5),
                      ),
                    _courseRow(course),
                  ],
                  const SizedBox(height: 8),
                  Padding(
                    padding: EdgeInsetsDirectional.only(
                      end: MealCountStepper.capInset,
                    ),
                    child: MealCourseTotal(total),
                  ),
                  const SizedBox(height: 24),
                  MealLimitsField(
                    active: active,
                    counts: _counts,
                    limitedIds: {
                      for (final entry in effectiveLimits.entries)
                        if (entry.value != null) entry.key,
                    },
                    onTap: _busy || active.isEmpty
                        ? null
                        : () => _openLimits(active),
                    onDefaultsTap: _busy
                        ? null
                        : () => showDefaultMealLimitsSheet(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
