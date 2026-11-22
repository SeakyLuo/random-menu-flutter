import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import '../../core/menu_store.dart';
import '../../core/models.dart';
import '../../ui/widgets.dart';
import '../../ui/library_layout.dart';
import '../random/random_recipe_card.dart';
import 'recipe_detail_page.dart';
import 'recipe_editor.dart';

class RecipeGrid extends StatelessWidget {
  const RecipeGrid({
    super.key,
    required this.recipes,
    this.bottom = 110,
    this.scrollKey,
    this.showCount = false,
    this.controller,
    this.physics,
    this.shrinkWrap = false,
    this.onOpen,
    this.cardBuilder,
    this.captionBuilder,
    this.titleBuilder,
    this.footer,
  });
  final List<Recipe> recipes;
  final double bottom;
  final PageStorageKey<String>? scrollKey;
  final bool showCount;
  final ScrollController? controller;
  final ScrollPhysics? physics;
  final bool shrinkWrap;
  final ValueChanged<Recipe>? onOpen;
  final Widget Function(Recipe)? cardBuilder;
  final Widget? Function(Recipe)? captionBuilder;
  final InlineSpan Function(Recipe)? titleBuilder;
  final Widget? footer;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = LibraryLayout.recipeColumns(
        context,
        constraints.maxWidth - 32,
      );
      final bottomPadding = bottom + MediaQuery.viewPaddingOf(context).bottom;
      return CustomScrollView(
        key: scrollKey,
        controller: controller,
        physics: physics,
        shrinkWrap: shrinkWrap,
        slivers: [
          if (showCount)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Text(
                  '共 ${recipes.length} 道菜',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              footer == null ? bottomPadding : 0,
            ),
            sliver: SliverMasonryGrid.count(
              crossAxisCount: columns,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              childCount: recipes.length,
              itemBuilder: (_, index) {
                final recipe = recipes[index];
                if (cardBuilder case final buildCard?) {
                  return KeyedSubtree(
                    key: ValueKey(recipe.id),
                    child: buildCard(recipe),
                  );
                }
                final card = RecipeLibraryCard(
                  key: ValueKey(recipe.id),
                  recipe: recipe,
                  titleSpan: titleBuilder?.call(recipe),
                  onOpen: onOpen == null ? null : () => onOpen!(recipe),
                );
                final caption = captionBuilder?.call(recipe);
                if (caption == null) return card;
                return Column(
                  key: ValueKey(recipe.id),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [card, caption],
                );
              },
            ),
          ),
          if (footer case final footer?)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, bottomPadding),
              sliver: SliverToBoxAdapter(child: footer),
            ),
        ],
      );
    },
  );
}

class RecipeLibraryCard extends StatefulWidget {
  const RecipeLibraryCard({
    super.key,
    required this.recipe,
    this.onOpen,
    this.titleSpan,
  });
  final Recipe recipe;
  final VoidCallback? onOpen;
  final InlineSpan? titleSpan;
  @override
  State<RecipeLibraryCard> createState() => _RecipeLibraryCardState();
}

class _RecipeLibraryCardState extends State<RecipeLibraryCard> {
  bool _saving = false;
  @override
  Widget build(BuildContext context) {
    final recipe = widget.recipe;
    return RandomRecipeCard(
      recipe: recipe,
      titleSpan: widget.titleSpan,
      compact: true,
      onOpen: widget.onOpen ?? () => showRecipeDetail(context, recipe.id),
      onLongPress: widget.onOpen == null
          ? () => editRecipe(context, recipe: recipe)
          : null,
      onFavorite: _saving
          ? null
          : () async {
              setState(() => _saving = true);
              await performAction(
                context,
                () => MenuScope.of(context).update(
                  MenuWriteScope.recipe(recipe.id),
                  (d) =>
                      d.recipes.firstWhere((r) => r.id == recipe.id).favorite =
                          false,
                ),
                success: '已取消收藏',
              );
              if (mounted) setState(() => _saving = false);
            },
    );
  }
}
