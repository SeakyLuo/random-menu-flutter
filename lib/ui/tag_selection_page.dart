import '../core/tag_path.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'library_widgets.dart';
import 'menu_bottom_sheet.dart';
import 'menu_tag.dart';
import 'tag_name_sheet.dart';
import 'widgets.dart';

Future<List<String>?> showTagSelectionSheet(
  BuildContext context, {
  required List<String> selected,
  required List<String> choices,
  required int limit,
  required String label,
}) => showMenuBottomSheet<List<String>>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Theme.of(context).colorScheme.surface,
  clipBehavior: Clip.antiAlias,
  constraints: BoxConstraints(
    maxWidth: 560,
    maxHeight: MediaQuery.sizeOf(context).height * .74,
  ),
  builder: (_) => TagSelectionPage._sheet(
    selected: selected,
    choices: choices,
    limit: limit,
    label: label,
  ),
);

class TagSelectionPage extends StatefulWidget {
  const TagSelectionPage({
    super.key,
    required this.selected,
    required this.choices,
    required this.limit,
    this.allowCreate = true,
    this.hierarchical = false,
    this.label = '标签',
  }) : _inSheet = false;

  const TagSelectionPage._sheet({
    required this.selected,
    required this.choices,
    required this.limit,
    required this.label,
  }) : allowCreate = false,
       hierarchical = false,
       _inSheet = true;

  final List<String> selected;
  final List<String> choices;
  final int limit;
  final bool allowCreate;
  final bool hierarchical;
  final String label;
  final bool _inSheet;

  @override
  State<TagSelectionPage> createState() => _TagSelectionPageState();
}

class _TagSelectionPageState extends State<TagSelectionPage> {
  late final _selected = [...widget.selected];
  late final _options = {...widget.choices, ...widget.selected}.toList();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(String tag) {
    final remaining = widget.hierarchical
        ? _selected
              .where(
                (selected) =>
                    !tagPathContains(selected, tag) &&
                    !tagPathContains(tag, selected),
              )
              .toList()
        : [..._selected];
    if (widget.limit == 1) {
      setState(() {
        _selected
          ..clear()
          ..add(tag);
      });
    } else if (remaining.length == widget.limit) {
      showToast(context, '最多添加${widget.limit}个${widget.label}');
    } else {
      setState(() {
        _selected
          ..clear()
          ..addAll(remaining)
          ..add(tag);
      });
    }
  }

  Future<void> _create() async {
    if (widget.limit > 1 && _selected.length == widget.limit) {
      showToast(context, '最多添加${widget.limit}个${widget.label}');
      return;
    }
    final tag = await showTagNameSheet(
      context,
      existing: _options,
      hierarchical: widget.hierarchical,
      label: widget.label,
    );
    if (!mounted || tag == null) return;
    setState(() {
      final paths = widget.hierarchical ? tagPathPrefixes(tag) : [tag];
      for (final path in paths) {
        if (!_options.contains(path)) _options.insert(0, path);
      }
    });
    _select(tag);
  }

  Widget _tag(String tag, {required bool selected}) {
    void activate() {
      if (selected) {
        setState(() => _selected.remove(tag));
      } else {
        _select(tag);
      }
    }

    return Semantics(
      label:
          '${selected ? '移除' : '选择'}${widget.label}${widget.hierarchical ? tagPathLabel(tag) : tag}',
      button: true,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: activate,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: MenuTag(
              widget.hierarchical ? tagPathLabel(tag) : tag,
              removable: selected,
              onRemove: activate,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sectionStyle = Theme.of(
      context,
    ).textTheme.labelLarge!.copyWith(color: scheme.onSurfaceVariant);
    final available = _options
        .where((tag) => !_selected.contains(tag))
        .toList();
    final selectedHeader = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(child: Text('已选', style: sectionStyle)),
          TextButton(
            onPressed: () => setState(_selected.clear),
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    final selectedTags = Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [for (final tag in _selected) _tag(tag, selected: true)],
      ),
    );
    final availableHeader = Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Text('可选${widget.label}', style: sectionStyle),
    );
    final availableTags = Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: available.isNotEmpty
          ? Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in available) _tag(tag, selected: false),
              ],
            )
          : Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: EmptyStateHint(
                _options.isEmpty
                    ? (widget.allowCreate
                          ? '还没有${widget.label}，点击右上角＋新建'
                          : '还没有可选${widget.label}')
                    : '所有${widget.label}都已选中',
              ),
            ),
    );
    final footer = FixedPageActions(
      padding: EdgeInsets.fromLTRB(
        widget._inSheet ? 16 : 24,
        12,
        widget._inSheet ? 16 : 24,
        16,
      ),
      children: [
        Expanded(
          child: FilledButton(
            onPressed: () => Navigator.pop(context, _selected),
            child: Text(
              widget.limit == 1
                  ? '完成选择'
                  : '完成 · 已选 ${_selected.length}/${widget.limit}',
            ),
          ),
        ),
      ],
    );
    if (widget._inSheet) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
            child: MenuAppBar(
              title: '选择${widget.label}',
              actions: [
                PageActionButton(
                  icon: Icons.close,
                  label: '关闭',
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView(
              primary: false,
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                if (_selected.isNotEmpty) ...[selectedHeader, selectedTags],
                if (_options.isNotEmpty) availableHeader,
                availableTags,
              ],
            ),
          ),
          footer,
        ],
      );
    }
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        titleSpacing: 0,
        backgroundColor: scheme.surface,
        title: MenuScrollTitle(
          controller: _scroll,
          child: Text('选择${widget.label}'),
        ),
        actions: [
          if (widget.allowCreate)
            PageActionButton(
              icon: Icons.add,
              label: '新建${widget.label}',
              onPressed: _create,
            ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final selectedHeight = math.min(
              112 * MediaQuery.textScalerOf(context).scale(14) / 14,
              constraints.maxHeight * .25,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                if (_selected.isNotEmpty) ...[
                  selectedHeader,
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: selectedHeight),
                    child: SingleChildScrollView(child: selectedTags),
                  ),
                ],
                availableHeader,
                Expanded(
                  child: ListView(
                    controller: _scroll,
                    padding: EdgeInsets.zero,
                    children: [availableTags],
                  ),
                ),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: footer,
    );
  }
}
