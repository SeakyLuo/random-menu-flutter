import 'package:flutter/material.dart';

import '../../core/menu_store.dart';
import '../../core/models.dart';
import '../../ui/library_layout.dart';
import '../../ui/library_widgets.dart';
import '../../ui/menu_bottom_sheet.dart';
import '../../ui/menu_icon.dart';
import '../../ui/recipe_selection_badge.dart';
import '../../ui/rolling_count.dart';
import '../../ui/search_field_bar.dart';
import '../../ui/widgets.dart';
import '../recipes/recipe_detail_page.dart';
import '../recipes/recipe_editor.dart';
import '../recipes/recipe_grid.dart';
import 'random_recipe_card.dart';

Future<void> showRandomPickerSheet(
  BuildContext context, {
  required ValueChanged<Iterable<String>> onRemoved,
}) => showMenuBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  enableDrag: false,
  clipBehavior: Clip.antiAlias,
  constraints: const BoxConstraints(maxWidth: double.infinity),
  builder: (_) => _RandomPickerSheet(onRemoved: onRemoved),
);

class _RandomPickerSheet extends StatefulWidget {
  const _RandomPickerSheet({required this.onRemoved});

  final ValueChanged<Iterable<String>> onRemoved;

  @override
  State<_RandomPickerSheet> createState() => _RandomPickerSheetState();
}

class _RandomPickerSheetState extends State<_RandomPickerSheet> {
  final _search = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  String _query = '';
  bool _searching = false;
  double _browseOffset = 0;
  ({String id, bool selected})? _pendingSelection;
  bool _finishAfterSelection = false;

  bool get _busy => _pendingSelection != null;

  @override
  void initState() {
    super.initState();
    _search.addListener(_searchChanged);
  }

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _searchChanged() {
    if (!_search.value.composing.isCollapsed) return;
    final query = _search.text.trim().toLowerCase();
    if (query == _query) return;
    setState(() => _query = query);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _openSearch() {
    _browseOffset = _scroll.hasClients ? _scroll.offset : 0;
    setState(() => _searching = true);
    if (MediaQuery.disableAnimationsOf(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focusSearch());
    }
  }

  void _focusSearch() {
    if (mounted && _searching) _focus.requestFocus();
  }

  void _closeSearch() {
    _focus.unfocus();
    _search.clear();
    setState(() => _searching = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _searching || !_scroll.hasClients) return;
      final position = _scroll.position;
      _scroll.jumpTo(
        _browseOffset.clamp(position.minScrollExtent, position.maxScrollExtent),
      );
    });
  }

  Future<void> _createRecipe() async {
    if (_busy) return;
    _focus.unfocus();
    final saved = await editRecipe(context);
    if (!mounted || !saved) return;
    _search.clear();
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _setRecipeSelected(
    MenuStore store,
    Recipe recipe, {
    required bool selected,
  }) async {
    if (_busy) return;
    setState(() => _pendingSelection = (id: recipe.id, selected: selected));
    var removed = false;
    final saved = await performAction(
      context,
      () => store.update(MenuWriteScope.settings, (data) {
        if (!selected) {
          removed = data.selectedMenu.remove(recipe.id);
        } else if (!data.selectedMenu.contains(recipe.id)) {
          data.selectedMenu.add(recipe.id);
        }
      }),
    );
    if (!mounted) return;
    if (saved && removed) widget.onRemoved([recipe.id]);
    final shouldFinish = _finishAfterSelection && saved;
    _finishAfterSelection = false;
    setState(() => _pendingSelection = null);
    if (shouldFinish) _finish();
  }

  void _finish() {
    if (_busy) {
      _finishAfterSelection = true;
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = MenuScope.of(context);
    final recipes = store.data.recipes;
    final selected = store.data.selectedMenu.toSet();
    if (_pendingSelection case final pending?) {
      if (pending.selected) {
        selected.add(pending.id);
      } else {
        selected.remove(pending.id);
      }
    }
    final libraryEmpty = recipes.isEmpty;
    final searchClearance = SearchFieldBar.clearance(context);
    final close = _busy ? null : () => Navigator.pop(context);
    final results = recipes.where((recipe) {
      return recipe.name.toLowerCase().contains(_query) ||
          recipe.tags.any((tag) => tag.toLowerCase().contains(_query));
    }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return PopScope(
      canPop: !_busy && !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy && _searching) _closeSearch();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          top: false,
          child: MenuPage(
            title: '添加菜品',
            maxWidth: LibraryLayout.maxWidth,
            actions: [
              IconButton(
                tooltip: '关闭',
                icon: const MenuIcon(Icons.close),
                onPressed: close,
              ),
            ],
            child: _pickerBody(
              context,
              count: selected.length,
              content: results.isEmpty
                  ? EmptyState(
                      icon: libraryEmpty ? Icons.edit_note : Icons.search_off,
                      title: libraryEmpty ? '还没有菜谱' : '没有找到相关菜谱',
                      message: libraryEmpty ? '添加菜谱后，就能选进菜单。' : '试试其他菜名或标签。',
                      padding: EdgeInsets.fromLTRB(
                        16,
                        24,
                        16,
                        _searching ? searchClearance : 24,
                      ),
                      actionLabel: libraryEmpty ? '添加菜谱' : '清除搜索',
                      actionIcon: libraryEmpty ? Icons.add : null,
                      onAction: libraryEmpty ? _createRecipe : _search.clear,
                    )
                  : RecipeGrid(
                      recipes: results,
                      controller: _scroll,
                      bottom: _searching ? searchClearance : 12,
                      footer: ListTile(
                        title: const Text('新建菜谱'),
                        trailing: const MenuIcon(Icons.chevron_right),
                        onTap: _busy ? null : _createRecipe,
                      ),
                      cardBuilder: (recipe) {
                        final inMenu = selected.contains(recipe.id);
                        return RandomRecipeCard(
                          recipe: recipe,
                          compact: true,
                          showAvailability: false,
                          showFavorite: false,
                          actionInset: 0,
                          onOpen: _busy
                              ? null
                              : () {
                                  _focus.unfocus();
                                  showRecipeDetail(context, recipe.id);
                                },
                          trailing: RecipeSelectionBadge(
                            hasPhoto: recipe.imagePaths.isNotEmpty,
                            tooltip: inMenu
                                ? '从菜单移除${recipe.name}'
                                : '添加${recipe.name}',
                            selected: inMenu,
                            onPressed: _busy
                                ? null
                                : () => _setRecipeSelected(
                                    store,
                                    recipe,
                                    selected: !inMenu,
                                  ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pickerBody(
    BuildContext context, {
    required Widget content,
    required int count,
  }) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final target = _searching ? 1.0 : 0.0;
    const hideFooter = Interval(0, .5, curve: Curves.easeInOutCubic);
    const showSearch = Interval(.5, 1, curve: Curves.easeInOutCubic);

    final footer = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Row(
        spacing: 10,
        children: [
          PageActionButton(
            icon: Icons.search,
            label: '搜索菜品',
            size: 48,
            onPressed: _busy ? null : _openSearch,
          ),
          Expanded(
            child: FilledButton(
              onPressed: _finish,
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('选好了 · '),
                  RollingCount(value: count),
                  const Text(' 道'),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    final search = SearchFieldBar(
      controller: _search,
      focusNode: _focus,
      onSubmitted: (_) => _focus.unfocus(),
      hintText: '搜索菜名、标签',
      autofocus: false,
      onClose: _closeSearch,
    );

    Widget layer(Widget child, {required bool active}) => ExcludeFocus(
      excluding: !active,
      child: ExcludeSemantics(
        excluding: !active,
        child: IgnorePointer(ignoring: !active, child: child),
      ),
    );

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: target, end: target),
      duration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 260),
      onEnd: reducedMotion ? null : _focusSearch,
      child: content,
      builder: (context, progress, child) => ClipRect(
        child: Stack(
          children: [
            Column(
              children: [
                Expanded(child: child!),
                ClipRect(
                  child: Align(
                    alignment: Alignment.topCenter,
                    heightFactor: 1 - hideFooter.transform(progress),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: layer(footer, active: !_searching),
                    ),
                  ),
                ),
              ],
            ),
            Positioned(
              left: 24,
              right: 24,
              bottom: 16,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: FractionalTranslation(
                    translation: Offset(
                      0,
                      1.5 * (1 - showSearch.transform(progress)),
                    ),
                    child: layer(search, active: _searching),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
