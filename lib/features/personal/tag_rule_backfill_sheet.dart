import 'package:flutter/material.dart';

import '../../core/menu_store.dart';
import '../../core/models.dart';
import '../../core/tag_patterns.dart';
import '../../ui/menu_bottom_sheet.dart';
import '../../ui/menu_sheet_button_style.dart';
import '../../ui/recipe_selection_badge.dart';
import '../../ui/widgets.dart';
import '../random/random_panels.dart';
import '../random/random_recipe_card.dart';
import '../recipes/recipe_detail_page.dart';
import '../recipes/recipe_grid.dart';

typedef TagRuleBackfillRecipe = ({Recipe recipe, List<String> tags});

Future<List<TagRuleBackfillRecipe>> collectTagRuleBackfill(
  Iterable<Recipe> recipes, {
  required List<String> tags,
  required String? expression,
  required List<String> keywords,
  required List<String> exclusions,
}) async {
  final candidates = [
    for (final recipe in recipes)
      if (!tags.every(recipe.tags.contains))
        (
          recipe: recipe,
          tags: tags.where((tag) => !recipe.tags.contains(tag)).toList(),
        ),
  ];
  if (expression == null) {
    return candidates
        .where(
          (item) => matchesTagKeywords(item.recipe.name, keywords, exclusions),
        )
        .toList();
  }

  final names = candidates.map((item) => item.recipe.name).toSet().toList();
  final matches = <String>{};
  const batchSize = 16;
  for (var offset = 0; offset < names.length; offset += batchSize) {
    final results = await Future.wait(
      names.skip(offset).take(batchSize).map((name) async {
        final matched = await matchLegacyPatterns([expression], name);
        return matched.isEmpty ? null : name;
      }),
    );
    matches.addAll(results.nonNulls);
  }
  return candidates
      .where((item) => matches.contains(item.recipe.name))
      .toList();
}

Future<void> showTagRuleBackfillSheet(
  BuildContext context, {
  required List<TagRuleBackfillRecipe> recipes,
}) => showMenuBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  enableDrag: false,
  builder: (_) => _TagRuleBackfillSheet(recipes: recipes),
);

class _TagRuleBackfillSheet extends StatefulWidget {
  const _TagRuleBackfillSheet({required this.recipes});

  final List<TagRuleBackfillRecipe> recipes;

  @override
  State<_TagRuleBackfillSheet> createState() => _TagRuleBackfillSheetState();
}

class _TagRuleBackfillSheetState extends State<_TagRuleBackfillSheet> {
  late final _selected = widget.recipes.map((item) => item.recipe.id).toSet();
  bool _saving = false;

  Future<void> _apply() async {
    if (_saving || _selected.isEmpty) return;
    final selected = {
      for (final item in widget.recipes)
        if (_selected.contains(item.recipe.id)) item.recipe.id: item,
    };
    var applied = 0;
    setState(() => _saving = true);
    final saved = await performAction(
      context,
      () => MenuScope.of(context).update(
        MenuWriteScope(recipeIds: selected.keys.toSet()),
        (data) {
          final catalog = {...data.recipeTags};
          for (final recipe in data.recipes) {
            final item = selected[recipe.id];
            if (item == null || item.recipe.name != recipe.name) continue;
            final additions = item.tags
                .where((tag) => !recipe.tags.contains(tag))
                .toList();
            if (additions.isEmpty) continue;
            recipe.tags = [...recipe.tags, ...additions];
            catalog.addAll(additions);
            applied++;
          }
          data.recipeTags = catalog.toList();
        },
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) {
      showToast(context, applied == 0 ? '当前没有可补打的菜谱' : '已为 $applied 道菜谱补打标签');
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .74,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              HomeSheetHeader(
                '补打标签',
                count: _selected.length,
                showClose: !_saving,
              ),
              Flexible(
                child: RecipeGrid(
                  recipes: widget.recipes.map((item) => item.recipe).toList(),
                  bottom: 8,
                  shrinkWrap: true,
                  cardBuilder: (recipe) {
                    final selected = _selected.contains(recipe.id);
                    return RandomRecipeCard(
                      recipe: recipe,
                      compact: true,
                      showAvailability: false,
                      onOpen: _saving
                          ? null
                          : () => showRecipeDetail(context, recipe.id),
                      actionInset: 0,
                      trailing: RecipeSelectionBadge(
                        hasPhoto: recipe.imagePaths.isNotEmpty,
                        tooltip: selected
                            ? '取消选择${recipe.name}'
                            : '选择${recipe.name}',
                        selected: selected,
                        onPressed: _saving
                            ? null
                            : () => setState(() {
                                if (selected) {
                                  _selected.remove(recipe.id);
                                } else {
                                  _selected.add(recipe.id);
                                }
                              }),
                      ),
                    );
                  },
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Divider(height: 1),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: menuSheetButtonStyle(context),
                    onPressed: _saving || _selected.isEmpty ? null : _apply,
                    child: Text(_saving ? '补打中…' : '确认补打'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
