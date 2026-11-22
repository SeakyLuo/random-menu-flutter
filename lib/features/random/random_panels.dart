import '../../ui/menu_bottom_sheet.dart';
import 'dart:math' show Random, min;
import 'package:flutter/material.dart';
import '../../core/menu_store.dart';
import '../../core/models.dart';
import '../../ui/glass_surface.dart';
import '../../ui/menu_icon.dart';
import '../../ui/menu_sheet_button_style.dart';
import '../../ui/library_widgets.dart';
import '../../ui/widgets.dart';
import '../../ui/rolling_count.dart';
import '../recipes/recipe_detail_page.dart';
import '../recipes/recipe_grid.dart';
import 'random_meal.dart';
import 'random_picker_sheet.dart';
import 'random_recipe_card.dart';
export 'random_filter_sheet.dart';

Future<T?> showHomeSheet<T>(
  BuildContext context, {
  required Widget child,
  bool fitContent = false,
  bool? showDragHandle,
}) => showMenuBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  showDragHandle: showDragHandle ?? !fitContent,
  useSafeArea: true,
  backgroundColor: Theme.of(context).colorScheme.surface,
  builder: (sheetContext) => LayoutBuilder(
    builder: (context, constraints) {
      final keyboard = MediaQuery.viewInsetsOf(sheetContext).bottom;
      final height = min(
        MediaQuery.sizeOf(sheetContext).height * .74,
        constraints.maxHeight - keyboard,
      );
      return Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: fitContent ? 0 : height,
            maxHeight: height,
          ),
          child: SafeArea(top: false, child: child),
        ),
      );
    },
  ),
);

class HomeSheetHeader extends StatelessWidget {
  const HomeSheetHeader(
    this.title, {
    super.key,
    this.count,
    this.action,
    this.showClose = true,
  });
  final String title;
  final int? count;
  final Widget? action;
  final bool showClose;
  TextStyle _countStyle(BuildContext context) => TextStyle(
    color: Theme.of(context).colorScheme.onSurfaceVariant,
    fontSize: 13,
    fontWeight: FontWeight.w400,
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
    child: Row(
      children: [
        Expanded(
          child: DefaultTextStyle.merge(
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            child: MenuTitleLine(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title),
                if (count != null) ...[
                  const SizedBox(width: 10),
                  RollingCount(value: count!, style: _countStyle(context)),
                  Text(' 道', style: _countStyle(context)),
                ],
              ],
            ),
          ),
        ),
        ?action,
        if (showClose)
          IconButton(
            tooltip: '关闭',
            onPressed: () => Navigator.pop(context),
            icon: const MenuIcon(Icons.close),
          ),
      ],
    ),
  );
}

enum RandomMenuAction { recipes }

class RandomMenuSheet extends StatefulWidget {
  const RandomMenuSheet({
    super.key,
    required this.onRemoved,
    required this.onStartMeal,
    required this.onRandom,
    required this.matches,
    required this.onFilter,
    required this.filterCount,
  });
  final ValueChanged<Iterable<String>> onRemoved;
  final VoidCallback onStartMeal;
  final Future<void> Function() onRandom;
  final bool Function(Recipe) matches;
  final Future<bool> Function({VoidCallback? onRecipes}) onFilter;
  final ValueGetter<int> filterCount;
  @override
  State<RandomMenuSheet> createState() => _RandomMenuSheetState();
}

class _RandomMenuSheetState extends State<RandomMenuSheet> {
  final _random = Random();
  bool _busy = false;

  Future<bool> _change(
    void Function(MenuData) edit, {
    Iterable<String> removed = const [],
  }) async {
    setState(() => _busy = true);
    final saved = await performAction(
      context,
      () => MenuScope.of(context).update(MenuWriteScope.settings, edit),
    );
    if (saved) widget.onRemoved(removed);
    if (mounted) setState(() => _busy = false);
    return saved;
  }

  Future<void> _swapDish(Recipe recipe) async {
    if (_busy) return;
    final removed = <String>[];
    final saved = await _change((draft) {
      final index = draft.selectedMenu.indexOf(recipe.id);
      if (index < 0) return;
      final plan = mealPlanFor(draft);
      final options = MealOptions(
        draft,
        widget.matches,
        plan.counts,
        templateName: plan.template,
        limitOverrides: plan.limitOverrides,
      );
      final selected = draft.selectedMenu.toSet();
      final alternatives = options.menuAlternatives(
        recipe,
        draft.recipes.where(
          (item) =>
              !selected.contains(item.id) &&
              item.hiddenRounds == 0 &&
              widget.matches(item),
        ),
      );
      if (alternatives.isEmpty) return;
      draft.selectedMenu[index] =
          alternatives[_random.nextInt(alternatives.length)].id;
      removed.add(recipe.id);
    }, removed: removed);
    if (mounted && saved && removed.isEmpty) {
      showToast(context, '没有符合条件的菜可换');
    }
  }

  Future<void> _randomize() async {
    setState(() => _busy = true);
    await widget.onRandom();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _filter() async {
    final changed = await widget.onFilter(
      onRecipes: () => Navigator.pop(context, RandomMenuAction.recipes),
    );
    if (mounted && changed) setState(() {});
  }

  Future<void> _clearMenu(List<Recipe> menu) async {
    final confirmed = await confirmAction(
      context,
      title: '清空菜单？',
      message: '菜单中的菜品将全部移出，菜谱和收藏会保留。',
      confirmLabel: '确认清空',
    );
    if (!mounted || !confirmed) return;
    await _change(
      (data) => data.selectedMenu.clear(),
      removed: menu.map((recipe) => recipe.id).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = MenuScope.of(context);
    final recipes = {for (final r in store.data.recipes) r.id: r};
    final menu = store.data.selectedMenu.reversed
        .map((id) => recipes[id]!)
        .toList();
    final isEmpty = menu.isEmpty;
    final addDish = _busy
        ? null
        : () => showRandomPickerSheet(context, onRemoved: widget.onRemoved);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        HomeSheetHeader(
          '菜单',
          count: isEmpty ? null : menu.length,
          showClose: false,
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PageActionButton(
                icon: Icons.shuffle,
                label: '随机',
                onPressed: _busy || recipes.isEmpty ? null : _randomize,
              ),
              PageActionButton(
                icon: Icons.filter_alt_outlined,
                label: '筛选菜谱',
                badgeCount: widget.filterCount(),
                onPressed: _busy ? null : _filter,
              ),
              PageActionButton(
                icon: Icons.cleaning_services_outlined,
                label: '清空菜单',
                onPressed: _busy || isEmpty ? null : () => _clearMenu(menu),
              ),
            ],
          ),
        ),
        Flexible(
          child: isEmpty
              ? const SizedBox(
                  height: 200,
                  child: EmptyState(
                    icon: Icons.restaurant_menu,
                    title: '菜单里还没有菜',
                    message: '选几道这餐想吃的菜。',
                  ),
                )
              : RecipeGrid(
                  recipes: menu,
                  bottom: 8,
                  shrinkWrap: true,
                  cardBuilder: (recipe) {
                    final hasPhoto = recipe.imagePaths.isNotEmpty;
                    return RandomRecipeCard(
                      recipe: recipe,
                      compact: true,
                      showAvailability: false,
                      actionInset: 0,
                      onOpen: _busy
                          ? null
                          : () => showRecipeDetail(context, recipe.id),
                      leading: _MenuDishAction(
                        icon: Icons.casino_outlined,
                        tooltip: '换掉${recipe.name}',
                        hasPhoto: hasPhoto,
                        leading: true,
                        onPressed: _busy ? null : () => _swapDish(recipe),
                      ),
                      trailing: _MenuDishAction(
                        icon: Icons.delete_outline,
                        tooltip: '移除${recipe.name}',
                        hasPhoto: hasPhoto,
                        onPressed: _busy
                            ? null
                            : () => _change(
                                (d) => d.selectedMenu.remove(recipe.id),
                                removed: [recipe.id],
                              ),
                      ),
                    );
                  },
                ),
        ),
        if (!isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Divider(height: 1),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Row(
            spacing: 10,
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  style: menuSheetButtonStyle(context, secondary: true),
                  onPressed: addDish,
                  icon: const MenuIcon(Icons.add, size: 18),
                  label: const Text('添加菜品', textAlign: TextAlign.center),
                ),
              ),
              Expanded(
                child: FilledButton.icon(
                  style: menuSheetButtonStyle(context),
                  onPressed: _busy || recipes.isEmpty
                      ? null
                      : widget.onStartMeal,
                  icon: const MenuIcon(Icons.restaurant_menu, size: 18),
                  label: Text(
                    isEmpty ? '开始配餐' : '继续配餐',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MenuDishAction extends StatelessWidget {
  const _MenuDishAction({
    required this.icon,
    required this.tooltip,
    required this.hasPhoto,
    required this.onPressed,
    this.leading = false,
  });

  final IconData icon;
  final String tooltip;
  final bool hasPhoto, leading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      alignment: leading
          ? AlignmentDirectional.topStart
          : AlignmentDirectional.topEnd,
      padding: leading
          ? const EdgeInsetsDirectional.only(top: 4, start: 4)
          : const EdgeInsetsDirectional.only(top: 4, end: 4),
      color: hasPhoto ? Colors.white : colors.onSurfaceVariant,
      onPressed: onPressed,
      icon: GlassSurface(
        radius: 16,
        blurSigma: 24,
        color: hasPhoto ? const Color(0x18ffffff) : colors.surface,
        borderColor: hasPhoto ? const Color(0x48ffffff) : colors.outlineVariant,
        child: SizedBox.square(
          dimension: 32,
          child: Center(child: MenuIcon(icon, size: 18)),
        ),
      ),
    );
  }
}
