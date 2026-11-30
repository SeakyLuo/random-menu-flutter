import 'dart:math' show min;
import 'package:flutter/material.dart';
import '../../core/menu_store.dart';
import '../../core/models.dart';
import '../../ui/library_widgets.dart';
import '../../ui/menu_icon.dart';
import '../../ui/menu_tag.dart';
import '../../ui/widgets.dart';
import 'tag_rule_editor.dart';

const _ruleDescription = '开启自动标签后，未填写标签的菜谱会按菜名匹配。关键词按包含匹配，命中排除词会跳过。正则匹配整个菜名。';

class TagRulesPage extends StatefulWidget {
  const TagRulesPage({super.key});
  @override
  State<TagRulesPage> createState() => _TagRulesPageState();
}

class _TagRulesPageState extends State<TagRulesPage> {
  final _scroll = ScrollController();
  int _visibleCount = 24;
  int _ruleCount = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_loadMore);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _loadMore() {
    if (_scroll.hasClients &&
        _scroll.position.extentAfter < 320 &&
        _visibleCount < _ruleCount) {
      setState(() => _visibleCount = min(_visibleCount + 24, _ruleCount));
    }
  }

  void _add() => showTagRuleEditor(context, mode: TagRuleMode.literal);

  @override
  Widget build(BuildContext context) {
    final data = MenuScope.of(context).data;
    final rules =
        [
          for (final rule in data.tagRules.entries)
            (
              mode: TagRuleMode.literal,
              key: rule.key,
              keywords: rule.value,
              exclusions: data.tagRuleExclusions[rule.key] ?? const <String>[],
              tags: data.tagsForLiteralRule(rule.key),
              createdAt: data.tagRuleCreatedAt[rule.key] ?? 0,
              legacyId:
                  data.legacyTagRuleIds[MenuData.tagRuleIdentity(
                    rule.key,
                    pattern: false,
                  )] ??
                  0,
            ),
          for (final rule in data.patternTagRules.entries)
            (
              mode: TagRuleMode.pattern,
              key: rule.key,
              keywords: [rule.key],
              exclusions: const <String>[],
              tags: rule.value,
              createdAt: data.patternTagRuleCreatedAt[rule.key] ?? 0,
              legacyId:
                  data.legacyTagRuleIds[MenuData.tagRuleIdentity(
                    rule.key,
                    pattern: true,
                  )] ??
                  0,
            ),
        ].indexed.toList()..sort((a, b) {
          final newestFirst = b.$2.createdAt.compareTo(a.$2.createdAt);
          if (newestFirst != 0) return newestFirst;
          final byId = b.$2.legacyId.compareTo(a.$2.legacyId);
          return byId != 0 ? byId : a.$1.compareTo(b.$1);
        });
    _ruleCount = rules.length;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadMore();
    });
    final visible = min(_visibleCount, rules.length);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: MenuScrollTitle(
          controller: _scroll,
          child: const Text(
            '自动标签',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Stack(
            fit: StackFit.expand,
            children: [
              rules.isEmpty
                  ? EmptyState(
                      icon: Icons.auto_awesome_outlined,
                      title: '还没有标签规则',
                      message: _ruleDescription,
                      actionIcon: Icons.add,
                      actionLabel: '添加标签规则',
                      onAction: _add,
                    )
                  : ListView.separated(
                      controller: _scroll,
                      padding: EdgeInsets.fromLTRB(
                        16,
                        8,
                        16,
                        100 + MediaQuery.viewPaddingOf(context).bottom,
                      ),
                      itemCount: visible + 1,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
                            child: Text(
                              _ruleDescription,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.5,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          );
                        }
                        final (_, rule) = rules[index - 1];
                        return _RuleRow(
                          keywords: rule.keywords,
                          exclusions: rule.exclusions,
                          mode: rule.mode,
                          tags: rule.tags,
                          onTap: () => showTagRuleEditor(
                            context,
                            mode: rule.mode,
                            existingKey: rule.key,
                          ),
                        );
                      },
                    ),
              if (rules.isNotEmpty)
                LibraryFab(label: '添加标签规则', bottom: 20, onPressed: _add),
            ],
          ),
        ),
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({
    required this.keywords,
    required this.exclusions,
    required this.mode,
    required this.tags,
    required this.onTap,
  });
  final List<String> keywords;
  final List<String> exclusions;
  final TagRuleMode mode;
  final List<String> tags;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget label(String text) => SizedBox(
      width: 48,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          height: 2,
          color: colors.onSurfaceVariant,
        ),
      ),
    );
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(2),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        label(mode == TagRuleMode.literal ? '关键词' : '正则'),
                        Expanded(
                          child: Text(
                            keywords.join('、'),
                            style: const TextStyle(
                              fontSize: 16,
                              height: 1.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (exclusions.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          label('排除'),
                          Expanded(
                            child: Text(
                              exclusions.join('、'),
                              style: TextStyle(color: colors.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        label('标签'),
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final tag in tags) MenuTagPill(tag),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              MenuIcon(
                Icons.chevron_right,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
