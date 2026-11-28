import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/menu_store.dart';
import '../../core/models.dart';
import '../../ui/library_widgets.dart';
import '../../ui/menu_icon.dart';
import '../../ui/widgets.dart';
import '../../ui/rolling_count.dart';
import '../recipes/recipe_detail_page.dart';
import '../recipes/recipe_empty_state.dart';
import 'random_deck.dart';
import 'random_meal.dart';
import 'random_meal_sheet.dart';
import 'random_menu_flow.dart';
import 'random_menu_thumbnail.dart';
import 'random_panels.dart';

class RandomPage extends StatefulWidget {
  const RandomPage({
    super.key,
    required this.onOpenRecipes,
    required this.onBusy,
  });
  final VoidCallback onOpenRecipes;
  final ValueChanged<bool> onBusy;
  @override
  State<RandomPage> createState() => _RandomPageState();
}

class _RandomPageState extends State<RandomPage> {
  final _seen = <String>{};
  final _preferred = <String>{};
  final _excluded = <String>{};
  final _queue = <String>[];
  final _deck = GlobalKey<RandomDeckState>();
  final _target = GlobalKey();
  final _rail = ScrollController();
  final _arrival = ValueNotifier(0.0);
  late final _canDropFromMenu = ValueNotifier(false);
  final _pageScroll = ScrollController();
  final _random = Random();
  bool _busy = false;
  String? _draggingFromMenu;
  Recipe? _arrivingRecipe;
  List<Recipe> _heldMenu = [];
  List<Recipe> _heldCards = [];

  bool _matches(Recipe recipe) =>
      (_preferred.isEmpty || recipe.tags.any(_preferred.contains)) &&
      !recipe.tags.any(_excluded.contains);

  List<Recipe> _matching(MenuData data) =>
      data.recipes.where(_matches).toList();
  List<Recipe> _available(MenuData data) => _matching(data)
      .where((r) => r.hiddenRounds == 0 && !data.selectedMenu.contains(r.id))
      .toList();
  void _reconcile(MenuData data) {
    final ids = _available(data).map((r) => r.id).toSet();
    _queue.removeWhere((id) => !ids.contains(id) || _seen.contains(id));
    final queued = _queue.toSet();
    final added =
        ids.where((id) => !queued.contains(id) && !_seen.contains(id)).toList()
          ..shuffle(_random);
    _queue.addAll(added);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_busy) return;
    final data = MenuScope.of(context).data;
    final tags = data.recipes.expand((r) => r.tags).toSet();
    _preferred.retainAll(tags);
    _excluded.retainAll(tags);
    _reconcile(data);
  }

  @override
  void dispose() {
    _rail.dispose();
    _arrival.dispose();
    _canDropFromMenu.dispose();
    _pageScroll.dispose();
    super.dispose();
  }

  List<Recipe> _menu(MenuData data) {
    final recipes = {for (final r in data.recipes) r.id: r};
    return data.selectedMenu.reversed.map((id) => recipes[id]!).toList();
  }

  List<Recipe> _cards(MenuData data) {
    final recipes = {for (final r in data.recipes) r.id: r};
    // Keep one covered candidate mounted before it becomes the third card.
    return _queue.take(4).map((id) => recipes[id]!).toList();
  }

  void _lock(bool busy) {
    if (busy) {
      final data = MenuScope.of(context).data;
      _heldMenu = _menu(data);
      _heldCards = _cards(data);
    }
    setState(() {
      _busy = busy;
      if (!busy) _arrivingRecipe = null;
    });
    widget.onBusy(busy);
  }

  Future<bool> _pick(PickAction action, Future<void> animation) async {
    final store = MenuScope.of(context);
    final current = _queue.first;
    if (action == PickAction.add) {
      setState(() => _arrivingRecipe = _heldCards.first);
    }
    var railAnimation = Future<void>.value();
    if (action == PickAction.add && _rail.hasClients) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _rail.jumpTo(0);
      } else {
        railAnimation = _rail.animateTo(
          0,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      }
    }
    final handoff = Future.wait([animation, railAnimation]);
    Object? failure;
    final saved = action == PickAction.skip
        ? Future.value(true)
        : () async {
            try {
              await store.update(
                MenuWriteScope.settings,
                (data) => data.selectedMenu.add(current),
                publishAfter: handoff,
              );
              return true;
            } catch (error, stack) {
              failure = error;
              debugPrint('Menu action failed: $error\n$stack');
              return false;
            }
          }();
    await handoff;
    final success = await saved;
    if (!mounted) return false;
    if (success) {
      setState(() {
        _seen.add(current);
        _queue.remove(current);
        _reconcile(store.data);
        _heldMenu = _menu(store.data);
        _heldCards = _cards(store.data);
        _arrivingRecipe = null;
        _arrival.value = 0;
      });
    } else if (failure != null) {
      // Report after the deck has returned to its resting position.
      Future<void>.delayed(
        MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 310),
        () {
          if (mounted) showToast(context, '操作未完成，请重试');
        },
      );
    }
    return success;
  }

  Future<void> _round({bool restore = false, bool decrement = true}) async {
    final store = MenuScope.of(context);
    _lock(true);
    final saved = await performAction(
      context,
      () => store.update(MenuWriteScope.recipesAll, (data) {
        for (final r in data.recipes) {
          if (restore) {
            r.hiddenRounds = 0;
          } else if (decrement && r.hiddenRounds > 0) {
            r.hiddenRounds--;
          }
        }
      }),
    );
    if (!mounted) return;
    if (saved) {
      setState(() {
        _seen.clear();
        _queue.clear();
        _reconcile(store.data);
      });
    }
    _lock(false);
  }

  Future<bool> _filter({VoidCallback? onRecipes}) async {
    final result = await showHomeSheet<(Set<String>, Set<String>)>(
      context,
      fitContent: true,
      child: RandomFilterSheet(
        header: const HomeSheetHeader('筛选菜谱'),
        preferred: _preferred,
        excluded: _excluded,
        onRecipes: onRecipes ?? widget.onOpenRecipes,
      ),
    );
    if (result == null || !mounted) return false;
    setState(() {
      _preferred
        ..clear()
        ..addAll(result.$1);
      _excluded
        ..clear()
        ..addAll(result.$2);
      _seen.clear();
      _queue.clear();
      _reconcile(MenuScope.of(context).data);
    });
    return true;
  }

  Future<void> _randomizeMeal() async {
    final store = MenuScope.of(context);
    late String message;
    final removed = <String>{};
    _lock(true);
    final saved = await performAction(
      context,
      () => store.update(MenuWriteScope.settings, (draft) {
        final plan = mealPlanFor(draft);
        final options = MealOptions(
          draft,
          _matches,
          plan.counts,
          templateName: plan.template,
          limitOverrides: plan.limitOverrides,
        );
        final planned = options.courses.fold(
          0,
          (count, course) => count + plan.counts[course.id]!,
        );
        if (planned == 0) {
          message = '请先设置配餐数量';
          return;
        }

        final existing = options
            .preview({})
            .existing
            .values
            .fold(0, (count, group) => count + group.length);
        final redraw = existing == planned;
        final previous = redraw ? draft.selectedMenu.toSet() : const <String>{};
        final drawOptions = redraw
            ? MealOptions(
                draft,
                _matches,
                plan.counts,
                templateName: plan.template,
                limitOverrides: plan.limitOverrides,
                redrawMenu: true,
              )
            : options;
        final rolled = drawOptions.roll(_random, previous, {});
        final ids = rolled.preview.values
            .expand((group) => group)
            .map((recipe) => recipe.id)
            .toList();

        if (redraw) {
          if (ids.length < planned) {
            message = '没有足够的菜换一桌';
            return;
          }
          if (ids.every(previous.contains)) {
            message = '没有其他搭配可换';
            return;
          }

          removed.addAll(previous.difference(ids.toSet()));
          draft.selectedMenu = ids;
          message = '已换一桌';
        } else {
          if (ids.isEmpty) {
            message = '没有符合搭配的菜可补';
            return;
          }
          final missing = planned - existing - ids.length;
          draft.selectedMenu.addAll(ids);
          message = missing == 0
              ? '已加入 ${ids.length} 道菜'
              : '已加入 ${ids.length} 道菜，还缺 $missing 道';
        }
        draft.currentMeal = plan;
      }),
    );
    if (!mounted) return;
    if (saved) {
      _seen.removeAll(removed);
      _reconcile(store.data);
    }
    _lock(false);
    if (saved) showToast(context, message);
  }

  Future<void> _openMenu() async {
    final before = {...MenuScope.of(context).data.selectedMenu};
    final action = await showHomeSheet<RandomMenuAction>(
      context,
      fitContent: true,
      showDragHandle: true,
      child: RandomMenuFlow(
        menu: (_, onStartMeal) => RandomMenuSheet(
          onStartMeal: onStartMeal,
          onRandom: _randomizeMeal,
          matches: _matches,
          onFilter: _filter,
          filterCount: () => _preferred.length + _excluded.length,
          onRemoved: (ids) {
            setState(() {
              _seen.removeAll(ids);
              _reconcile(MenuScope.of(context).data);
            });
          },
        ),
        meal: (sheetContext, onMenu) {
          void openRecipes() =>
              Navigator.pop(sheetContext, RandomMenuAction.recipes);

          return RandomMealSheet(
            matches: _matches,
            onFilter: () => _filter(onRecipes: openRecipes),
            onMenu: onMenu,
            onOpenRecipes: openRecipes,
          );
        },
      ),
    );
    if (!mounted) return;
    setState(() {
      _seen.removeAll(
        before.difference(MenuScope.of(context).data.selectedMenu.toSet()),
      );
      _reconcile(MenuScope.of(context).data);
    });
    if (action == RandomMenuAction.recipes) widget.onOpenRecipes();
  }

  void _startMenuDrag(String id) {
    if (_busy) return;
    _draggingFromMenu = id;
    _lock(true);
  }

  void _finishMenuDrag(String id, bool accepted) {
    if (_draggingFromMenu != id) return;
    _draggingFromMenu = null;
    _canDropFromMenu.value = false;
    if (accepted) {
      _removeFromMenu(id);
    } else {
      _reconcile(MenuScope.of(context).data);
      _lock(false);
    }
  }

  Future<void> _removeFromMenu(String id) async {
    final store = MenuScope.of(context);
    if (!_busy) _lock(true);
    final saved = await performAction(
      context,
      () => store.update(
        MenuWriteScope.settings,
        (data) => data.selectedMenu.remove(id),
      ),
    );
    if (!mounted) return;
    if (saved) _seen.remove(id);
    _reconcile(store.data);
    if (saved && _queue.remove(id)) _queue.insert(0, id);
    _lock(false);
  }

  void _open(Recipe recipe) => showRecipeDetail(context, recipe.id);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final data = MenuScope.of(context).data;
    final cards = _busy ? _heldCards : _cards(data);
    final filterAction = PageActionButton(
      icon: Icons.filter_alt_outlined,
      label: '筛选菜谱',
      badgeCount: _preferred.length + _excluded.length,
      onPressed: _busy ? null : _filter,
    );
    return ColoredBox(
      color: dark ? const Color(0xff111c17) : const Color(0xfff4f9f5),
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                final minHeight = scale > 1.3 ? 760.0 * scale / 1.3 : 600.0;
                final height = max(constraints.maxHeight, minHeight);
                return SingleChildScrollView(
                  controller: _pageScroll,
                  child: SizedBox(
                    height: height,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (data.recipes.isEmpty)
                            MenuAppBar(
                              title: '菜单',
                              onTitleTap: () =>
                                  scrollMenuToTop(context, _pageScroll),
                              actions: [filterAction],
                            )
                          else ...[
                            _overview(
                              context,
                              _busy ? _heldMenu : _menu(data),
                              filterAction,
                            ),
                            const SizedBox(height: 16),
                          ],
                          Expanded(
                            child: DragTarget<String>(
                              onWillAcceptWithDetails: (details) {
                                final accept =
                                    _draggingFromMenu == details.data;
                                _canDropFromMenu.value = accept;
                                return accept;
                              },
                              onLeave: (_) => _canDropFromMenu.value = false,
                              builder: (context, _, _) => cards.isNotEmpty
                                  ? RandomDeck(
                                      key: _deck,
                                      enabled: !_busy,
                                      recipes: cards,
                                      target: _target,
                                      onAction: _pick,
                                      onBusy: _lock,
                                      onProgress: (value) =>
                                          _arrival.value = value,
                                      onOpen: () => _open(cards.first),
                                      onFavorite: () async {
                                        _lock(true);
                                        await performAction(
                                          context,
                                          () => MenuScope.of(context).update(
                                            MenuWriteScope.settings,
                                            (d) =>
                                                d.recipes
                                                        .firstWhere(
                                                          (r) =>
                                                              r.id ==
                                                              cards.first.id,
                                                        )
                                                        .favorite =
                                                    false,
                                          ),
                                        );
                                        if (mounted) _lock(false);
                                      },
                                    )
                                  : data.recipes.isEmpty
                                  ? const RecipeEmptyState()
                                  : _empty(data),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _overview(
    BuildContext context,
    List<Recipe> menu,
    Widget filterAction,
  ) {
    final arriving = _arrivingRecipe;
    final shownMenu = arriving == null ? menu : [arriving, ...menu];
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final countStyle = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final nameHeight =
        (MediaQuery.textScalerOf(context).scale(RandomMenuThumbnail.nameSize) *
                RandomMenuThumbnail.nameLineHeight)
            .ceilToDouble();

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _busy ? null : _openMenu,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          spacing: 8,
                          children: [
                            Text(
                              '菜单',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (menu.isNotEmpty)
                              Row(
                                children: [
                                  RollingCount(
                                    value: menu.length,
                                    style: countStyle,
                                  ),
                                  Text(' 道', style: countStyle),
                                ],
                              ),
                            MenuIcon(
                              Icons.chevron_right,
                              size: 14,
                              color: colors.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                    PageActionButton(
                      icon: Icons.shuffle,
                      label: '随机配菜',
                      onPressed: _busy ? null : _randomizeMeal,
                    ),
                    filterAction,
                  ],
                ),
                const SizedBox(height: 4),
                LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = 8.0;
                    final width = min(
                      48.0,
                      (constraints.maxWidth - gap * 4) / 5,
                    );
                    final slot = width + gap;
                    return SizedBox(
                      height: width + 5 + nameHeight,
                      child: Stack(
                        children: [
                          Positioned(
                            left: 0,
                            top: 0,
                            child: SizedBox.square(
                              key: _target,
                              dimension: width,
                            ),
                          ),
                          if (menu.isEmpty)
                            Positioned.fill(
                              child: ValueListenableBuilder<double>(
                                valueListenable: _arrival,
                                builder: (context, progress, child) => Opacity(
                                  opacity: 1 - menuArrivalBlend(progress),
                                  child: child,
                                ),
                                child: const Center(
                                  child: EmptyStateHint('把想吃的菜拖到这里'),
                                ),
                              ),
                            ),
                          if (shownMenu.isNotEmpty)
                            Positioned.fill(
                              key: const ValueKey('menu rail'),
                              right: arriving == null ? 0 : -slot,
                              child: ClipRect(
                                child: ValueListenableBuilder<double>(
                                  valueListenable: _arrival,
                                  builder: (context, progress, child) =>
                                      Transform.translate(
                                        offset: Offset(
                                          arriving == null
                                              ? 0
                                              : -slot * (1 - progress),
                                          0,
                                        ),
                                        child: child,
                                      ),
                                  child: ListView.separated(
                                    controller: _rail,
                                    scrollDirection: Axis.horizontal,
                                    physics: _busy
                                        ? const NeverScrollableScrollPhysics()
                                        : null,
                                    itemCount: shownMenu.length,
                                    findItemIndexCallback: (key) {
                                      final id =
                                          (key as ValueKey<String>).value;
                                      final index = shownMenu.indexWhere(
                                        (recipe) => recipe.id == id,
                                      );
                                      return index == -1 ? null : index;
                                    },
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(width: gap),
                                    itemBuilder: (context, index) {
                                      final recipe = shownMenu[index];
                                      final isArriving =
                                          recipe.id == arriving?.id;
                                      return ValueListenableBuilder<double>(
                                        key: ValueKey(recipe.id),
                                        valueListenable: _arrival,
                                        builder: (context, progress, child) =>
                                            Transform.translate(
                                              offset: Offset(
                                                isArriving
                                                    ? slot * (1 - progress)
                                                    : 0,
                                                0,
                                              ),
                                              child: Opacity(
                                                opacity: isArriving
                                                    ? menuArrivalBlend(progress)
                                                    : 1,
                                                child: child,
                                              ),
                                            ),
                                        child: RandomMenuThumbnail(
                                          recipe: recipe,
                                          width: width,
                                          enabled: !_busy,
                                          canDrop: _canDropFromMenu,
                                          onOpen: _openMenu,
                                          onDragStarted: () =>
                                              _startMenuDrag(recipe.id),
                                          onDragEnd: (accepted) =>
                                              _finishMenuDrag(
                                                recipe.id,
                                                accepted,
                                              ),
                                          onRemove: () =>
                                              _removeFromMenu(recipe.id),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _empty(MenuData data) {
    final matching = _matching(data);
    final available = _available(data);
    final hidden = matching.any(
      (r) => r.hiddenRounds > 0 && !data.selectedMenu.contains(r.id),
    );
    final noMatch = matching.isEmpty;
    return EmptyState(
      icon: noMatch ? Icons.filter_alt_outlined : Icons.check,
      title: noMatch
          ? '换个口味，继续挑'
          : hidden && available.isEmpty
          ? '这些菜暂时休息一下'
          : '这一轮挑完了',
      message: noMatch ? '现有菜谱里没有符合这次筛选的菜，可以调整标签。' : '已选的菜会保留，也可以直接添加这餐想吃的菜。',
      actions: [
        if (noMatch) ...[
          FilledButton(onPressed: _filter, child: const Text('调整筛选')),
          TextButton(
            onPressed: () => setState(() {
              _preferred.clear();
              _excluded.clear();
              _seen.clear();
              _queue.clear();
              _reconcile(data);
            }),
            child: const Text('清除筛选'),
          ),
        ] else ...[
          if (available.isNotEmpty)
            FilledButton(
              onPressed: _busy ? null : () => _round(),
              child: const Text('再抽一轮'),
            ),
          if (hidden)
            TextButton(
              onPressed: _busy ? null : () => _round(restore: true),
              child: const Text('恢复暂时隐藏的菜'),
            ),
          OutlinedButton(
            onPressed: _busy ? null : _openMenu,
            child: Text(data.selectedMenu.isEmpty ? '自己添加菜品' : '查看菜单'),
          ),
          TextButton(
            onPressed: _busy ? null : _filter,
            child: const Text('调整筛选'),
          ),
        ],
      ],
    );
  }
}
