import '../../ui/menu_bottom_sheet.dart';
import '../../ui/menu_field_label.dart';
import '../../ui/tag_selection_field.dart';
import '../recipes/recipe_search.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../core/menu_store.dart';
import '../../core/models.dart';
import '../../core/tag_patterns.dart';
import '../../ui/widgets.dart';
import '../../ui/menu_icon.dart';
import '../../ui/menu_sheet_button_style.dart';
import 'tag_rule_backfill_sheet.dart';

enum TagRuleMode { literal, pattern }

typedef _RuleDraft = ({
  String key,
  List<String> tags,
  List<String> keywords,
  List<String> exclusions,
});

Future<void> showTagRuleEditor(
  BuildContext context, {
  required TagRuleMode mode,
  String? existingKey,
}) => showMenuBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  enableDrag: false,
  showDragHandle: true,
  constraints: const BoxConstraints(maxWidth: 560),
  builder: (_) => _TagRuleEditor(mode: mode, existingKey: existingKey),
);

class _TagRuleEditor extends StatefulWidget {
  const _TagRuleEditor({required this.mode, this.existingKey});
  final TagRuleMode mode;
  final String? existingKey;
  @override
  State<_TagRuleEditor> createState() => _TagRuleEditorState();
}

class _TagRuleEditorState extends State<_TagRuleEditor> {
  final _expression = TextEditingController();
  final _keywords = TextEditingController();
  final _exclusions = TextEditingController();
  final _tagsByMode = <TagRuleMode, List<String>>{};
  late TagRuleMode _mode = widget.mode;
  bool _initialized = false;
  bool _saving = false;
  bool _previewing = false;
  bool get _busy => _saving || _previewing;
  bool _confirmDelete = false;
  bool _confirmingDiscard = false;
  late String _originalMatch;
  late String _originalExclusions;
  late List<String> _originalTags;
  bool get _pattern => _mode == TagRuleMode.pattern;
  List<String> get _tags => _tagsByMode[_mode]!;
  bool get _dirty =>
      _mode != widget.mode ||
      (_pattern ? _expression.text : _keywords.text) != _originalMatch ||
      (!_pattern && _exclusions.text != _originalExclusions) ||
      !listEquals(_tags, _originalTags);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final data = MenuScope.of(context).data;
      final existingKey = widget.existingKey;
      _tagsByMode[_mode] = existingKey == null
          ? []
          : _pattern
          ? data.patternTagRules[existingKey]!
          : [existingKey];
      if (_pattern) {
        _expression.text = existingKey ?? '';
      } else if (existingKey != null) {
        _keywords.text = data.tagRules[existingKey]!.join('、');
        _exclusions.text = data.tagRuleExclusions[existingKey]?.join('、') ?? '';
      }
      _originalMatch = _pattern ? _expression.text : _keywords.text;
      _originalExclusions = _exclusions.text;
      _originalTags = _tags;
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _expression.dispose();
    _keywords.dispose();
    _exclusions.dispose();
    super.dispose();
  }

  List<String> _split(String value) => value
      .split(RegExp('[、,，\n]'))
      .map((word) => word.trim())
      .where((word) => word.isNotEmpty)
      .toSet()
      .toList();

  void _selectMode(TagRuleMode mode) {
    if (_busy || mode == _mode) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _tagsByMode.putIfAbsent(mode, () => _tags);
      _mode = mode;
    });
  }

  _RuleDraft? _draft() {
    final store = MenuScope.of(context);
    if (_pattern && _expression.text.trim().isEmpty) {
      showToast(context, '请输入正则表达式');
      return null;
    }
    final keywords = _pattern ? const <String>[] : _split(_keywords.text);
    if (!_pattern && keywords.isEmpty) {
      showToast(context, '请至少填写一个命中关键词');
      return null;
    }
    if (_tags.isEmpty || (_pattern ? _tags.length > 10 : _tags.length != 1)) {
      showToast(context, _pattern ? '请选择 1–10 个标签' : '关键词模式请选择一个标签');
      return null;
    }
    final key = _pattern ? _expression.text : _tags.single;
    final rules = _pattern ? store.data.patternTagRules : store.data.tagRules;
    if (rules.containsKey(key) &&
        (_mode != widget.mode || key != widget.existingKey)) {
      showToast(context, _pattern ? '这条正则已存在' : '该标签已有关键词规则，请编辑已有规则');
      return null;
    }
    return (
      key: key,
      tags: _tags,
      keywords: keywords,
      exclusions: _pattern ? const [] : _split(_exclusions.text),
    );
  }

  void _removeRule(MenuData data, String key) {
    data.legacyTagRuleIds.remove(
      MenuData.tagRuleIdentity(
        key,
        pattern: widget.mode == TagRuleMode.pattern,
      ),
    );
    if (widget.mode == TagRuleMode.pattern) {
      data.patternTagRules.remove(key);
      data.patternTagRuleCreatedAt.remove(key);
    } else {
      data.tagRules.remove(key);
      data.tagRuleCreatedAt.remove(key);
      data.tagRuleExclusions.remove(key);
    }
  }

  void _saveRule(MenuData data, _RuleDraft rule) {
    final previousKey = widget.existingKey;
    final originalTimes = widget.mode == TagRuleMode.pattern
        ? data.patternTagRuleCreatedAt
        : data.tagRuleCreatedAt;
    final createdAt = previousKey == null
        ? DateTime.now().microsecondsSinceEpoch
        : originalTimes[previousKey];
    final sameMode = _mode == widget.mode;
    final target = _pattern ? data.patternTagRules : data.tagRules;
    final values = _pattern ? rule.tags : rule.keywords;
    final updated = previousKey != null && sameMode
        ? {
            for (final entry in target.entries)
              if (entry.key == previousKey)
                rule.key: values
              else
                entry.key: entry.value,
          }
        : {...target, rule.key: values};
    if (previousKey != null) {
      final legacyId =
          data.legacyTagRuleIds[MenuData.tagRuleIdentity(
            previousKey,
            pattern: widget.mode == TagRuleMode.pattern,
          )];
      _removeRule(data, previousKey);
      if (legacyId != null) {
        data.legacyTagRuleIds[MenuData.tagRuleIdentity(
              rule.key,
              pattern: _pattern,
            )] =
            legacyId;
      }
    }
    if (_pattern) {
      data.patternTagRules = updated;
      if (createdAt != null) data.patternTagRuleCreatedAt[rule.key] = createdAt;
    } else {
      data.tagRules = updated;
      if (createdAt != null) data.tagRuleCreatedAt[rule.key] = createdAt;
      if (rule.exclusions.isNotEmpty) {
        data.tagRuleExclusions[rule.key] = rule.exclusions;
      }
    }
    data.recipeTags = {...data.recipeTags, ...rule.tags}.toList();
  }

  Future<void> _save() async {
    if (_busy) return;
    final rule = _draft();
    if (rule == null) return;
    final store = MenuScope.of(context);
    setState(() => _saving = true);
    if (!await _validatePattern(rule.key)) {
      if (mounted) setState(() => _saving = false);
      return;
    }
    if (!mounted) return;
    final success = await performAction(
      context,
      () => store.update(
        MenuWriteScope.settings,
        (draft) => _saveRule(draft, rule),
      ),
      success: '规则已保存',
    );
    if (!mounted) return;
    if (success) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  Future<bool> _validatePattern(String key) async {
    if (_pattern) {
      try {
        await validateLegacyPatterns([key]);
      } on FormatException catch (error) {
        if (mounted) {
          showToast(context, error.message);
        }
        return false;
      } catch (error, stack) {
        debugPrint('Tag rule validation failed: $error\n$stack');
        if (mounted) {
          showToast(context, '规则校验未完成，请重试');
        }
        return false;
      }
    }
    return mounted;
  }

  Future<void> _preview() async {
    if (_busy) return;
    final rule = _draft();
    if (rule == null) return;
    FocusScope.of(context).unfocus();
    final store = MenuScope.of(context);
    setState(() => _previewing = true);
    if (!await _validatePattern(rule.key)) {
      if (mounted) setState(() => _previewing = false);
      return;
    }
    if (!mounted) return;
    late List<TagRuleBackfillRecipe> recipes;
    final ready = await performAction(context, () async {
      recipes = await collectTagRuleBackfill(
        store.data.recipes,
        tags: rule.tags,
        expression: _pattern ? rule.key : null,
        keywords: rule.keywords,
        exclusions: rule.exclusions,
      );
    });
    if (!mounted) return;
    setState(() => _previewing = false);
    if (!ready) return;
    if (recipes.isEmpty) {
      showToast(context, '没有需要补打的菜谱');
      return;
    }
    await showTagRuleBackfillSheet(context, recipes: recipes);
  }

  Future<void> _close() async {
    if (_busy || _confirmingDiscard) return;
    if (_dirty) {
      _confirmingDiscard = true;
      FocusScope.of(context).unfocus();
      final discard = await confirmAction(
        context,
        title: '放弃未保存的修改？',
        message: '关闭后，本次编辑的内容将丢失。',
        confirmLabel: '放弃修改',
      );
      _confirmingDiscard = false;
      if (!discard || !mounted) return;
    }
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    setState(() => _saving = true);
    final success = await performAction(
      context,
      () => MenuScope.of(context).update(
        MenuWriteScope.settings,
        (draft) => _removeRule(draft, widget.existingKey!),
      ),
      success: '规则已删除',
    );
    if (!mounted) return;
    if (success) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  Widget _conditionField(
    String label,
    TextEditingController controller,
    String hint, {
    bool required = false,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MenuFieldLabel(label, isRequired: required),
      TextField(
        controller: controller,
        enabled: !_busy,
        style: const TextStyle(fontSize: 15),
        minLines: 1,
        maxLines: 4,
        decoration: InputDecoration(hintText: hint),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    const formInset = EdgeInsets.symmetric(horizontal: 8);
    final conditions = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const MenuFieldLabel('匹配方式', bottomSpacing: 0),
        RadioGroup<TagRuleMode>(
          groupValue: _mode,
          onChanged: (mode) => _selectMode(mode!),
          child: Row(
            children: [
              for (final mode in TagRuleMode.values)
                Expanded(
                  child: RadioListTile<TagRuleMode>(
                    value: mode,
                    enabled: !_busy,
                    selected: mode == _mode,
                    activeColor: colors.primary,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    title: Text(mode == TagRuleMode.literal ? '关键词' : '正则'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_pattern)
          _conditionField('正则表达式', _expression, '例如：.*鱼.*', required: true)
        else ...[
          _conditionField('命中关键词', _keywords, '例如：包', required: true),
          const SizedBox(height: 12),
          _conditionField('排除关键词', _exclusions, '例如：包心菜、包菜、肚包肉'),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '用顿号、逗号或换行分隔。命中任一排除词即跳过。',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ),
        ],
      ],
    );
    final data = MenuScope.of(context).data;
    final tagsField = TagSelectionField(
      label: !_pattern && _tags.length > 1 ? '关键词模式请选择一个标签' : '对应的标签',
      selected: _tags,
      choices: {
        ...orderedRecipeTags(data),
        ...data.tagRules.keys,
        ...data.patternTagRules.values.expand((tags) => tags),
      }.toList(),
      busy: _busy,
      limit: _pattern ? 10 : 1,
      onChanged: (tags) => setState(() => _tagsByMode[_mode] = tags),
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .88 - keyboard,
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: formInset,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _confirmDelete
                                ? '删除这条规则？'
                                : widget.existingKey == null
                                ? '添加标签规则'
                                : '编辑标签规则',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (!_confirmDelete && widget.existingKey != null)
                          IconButton(
                            tooltip: '删除规则',
                            style: IconButton.styleFrom(
                              foregroundColor: colors.error,
                            ),
                            onPressed: _busy
                                ? null
                                : () {
                                    FocusScope.of(context).unfocus();
                                    setState(() => _confirmDelete = true);
                                  },
                            icon: const MenuIcon(Icons.delete_outline),
                          ),
                        IconButton(
                          tooltip: '关闭',
                          onPressed: _busy ? null : _close,
                          icon: const MenuIcon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Flexible(
                    child: SingleChildScrollView(
                      child: _confirmDelete
                          ? Padding(
                              padding: formInset,
                              child: Text(
                                '删除“$_originalMatch”的自动标签规则？删除后不再使用这条规则，已有菜谱标签不受影响。',
                                style: const TextStyle(
                                  fontSize: 16,
                                  height: 1.6,
                                ),
                              ),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(padding: formInset, child: conditions),
                                const SizedBox(height: 20),
                                Padding(padding: formInset, child: tagsField),
                                const SizedBox(height: 16),
                                const Padding(
                                  padding: formInset,
                                  child: Divider(height: 1),
                                ),
                                ListTile(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  contentPadding: formInset,
                                  leading: const MenuIcon(Icons.label_outline),
                                  title: Text(_previewing ? '正在匹配…' : '补打标签'),
                                  trailing: const MenuIcon(
                                    Icons.chevron_right,
                                    size: 16,
                                  ),
                                  onTap: _busy ? null : _preview,
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Padding(
                    padding: formInset,
                    child: Row(
                      spacing: 12,
                      children: [
                        if (_confirmDelete) ...[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _saving
                                  ? null
                                  : () =>
                                        setState(() => _confirmDelete = false),
                              child: const Text('取消'),
                            ),
                          ),
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: colors.error,
                                foregroundColor: colors.onError,
                              ),
                              onPressed: _saving ? null : _delete,
                              child: Text(_saving ? '删除中…' : '删除规则'),
                            ),
                          ),
                        ] else ...[
                          Expanded(
                            child: FilledButton(
                              style: menuSheetButtonStyle(context),
                              onPressed: _busy ? null : _save,
                              child: Text(_saving ? '保存中…' : '保存'),
                            ),
                          ),
                        ],
                      ],
                    ),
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
