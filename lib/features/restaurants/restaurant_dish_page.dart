import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../core/menu_store.dart';
import '../../core/models.dart';
import '../../core/photo_storage.dart';
import '../../ui/menu_icon.dart';
import '../../ui/photo_page_indicator.dart';
import '../../ui/widgets.dart';
import '../../ui/menu_popup.dart';
import '../media/media_actions.dart';
import 'restaurant_dish_summary.dart';
import 'visit_detail_page.dart';
import 'visit_dish_sheet.dart';
import 'restaurant_food_summary.dart';
import 'restaurant_cover_action.dart';

class RestaurantDishPage extends StatefulWidget {
  const RestaurantDishPage({
    super.key,
    required this.restaurantId,
    required this.name,
    this.sourceVisitId,
    this.sourceItemIndex,
  }) : previewCurrency = MenuCurrency.cny,
       previewDish = null,
       previewPackage = null;
  RestaurantDishPage.preview({
    super.key,
    required VisitDish dish,
    required VisitPackage package,
    this.previewCurrency = MenuCurrency.cny,
  }) : restaurantId = '',
       name = dish.name,
       sourceVisitId = null,
       sourceItemIndex = null,
       previewDish = dish,
       previewPackage = package;
  final String restaurantId;
  final String name;
  final String? sourceVisitId;
  final int? sourceItemIndex;
  final VisitDish? previewDish;
  final MenuCurrency previewCurrency;
  final VisitPackage? previewPackage;
  @override
  State<RestaurantDishPage> createState() => _RestaurantDishPageState();
}

class _RestaurantDishPageState extends State<RestaurantDishPage> {
  final _photos = PageController();
  int _photo = 0;
  bool _savingCover = false;
  late String _name = widget.name;
  late String? _sourceVisitId = widget.sourceVisitId;
  late int? _sourceItemIndex = widget.sourceItemIndex;
  RestaurantDishSummary? _dish;
  List<String> _photoCandidates = [];
  List<String> _paths = [];
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _refreshDish();
  }

  void _refreshDish() {
    final preview = widget.previewDish;
    if (preview != null) {
      _dish = RestaurantDishSummary(preview.name)
        ..paths.addAll(preview.imagePaths);
    } else {
      final restaurant = MenuScope.of(
        context,
      ).data.restaurants.firstWhere((r) => r.id == widget.restaurantId);
      _dish = restaurantDishSummaries(restaurant, includeNonDishes: true)
          .where(
            (dish) => _name.isEmpty
                ? dish.history.first.visit.id == _sourceVisitId &&
                      dish.history.first.index == _sourceItemIndex
                : dish.name == _name,
          )
          .firstOrNull;
    }
    final paths = _dish?.paths.toSet().toList() ?? const <String>[];
    if (listEquals(_photoCandidates, paths)) return;
    _photoCandidates = paths;
    _setPhotoPaths(paths);
    if (paths.length > 1) _deduplicatePhotos(paths);
  }

  Future<void> _deduplicatePhotos(List<String> candidates) async {
    await performAction(context, () async {
      final paths = await PhotoStorage.distinctPhotoPaths(candidates);
      if (!mounted ||
          !identical(_photoCandidates, candidates) ||
          listEquals(_paths, paths)) {
        return;
      }
      setState(() => _setPhotoPaths(paths));
    });
  }

  void _setPhotoPaths(List<String> paths) {
    _paths = paths;
    _photo = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _photos.hasClients) _photos.jumpToPage(0);
    });
  }

  Future<void> _editDish(
    ({Visit visit, VisitDish dish, int index}) entry, {
    bool followEditedDish = false,
  }) async {
    final snapshot = jsonEncode(entry.dish.toJson());
    final saved = await editSavedVisitDish(
      context,
      restaurantId: widget.restaurantId,
      visitId: entry.visit.id,
      itemIndex: entry.index,
      item: entry.dish,
      matchingItems: entry.visit.items
          .where((item) => jsonEncode(item.toJson()) == snapshot)
          .length,
    );
    if (!mounted || saved == null || !followEditedDish) return;
    setState(() {
      _name = saved.item.name;
      _sourceVisitId = entry.visit.id;
      _sourceItemIndex = saved.index;
      _refreshDish();
    });
  }

  @override
  void dispose() {
    _photos.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dish = _dish;
    final paths = _paths;
    if (dish == null) {
      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          title: MenuScrollTitle(child: const Text('菜品详情')),
          leading: IconButton(
            tooltip: '返回',
            onPressed: () => Navigator.pop(context),
            icon: const MenuIcon(Icons.arrow_back),
          ),
        ),
        body: EmptyState(
          icon: Icons.ramen_dining_outlined,
          title: '这道菜已没有记录',
          message: '返回餐厅，继续看看其他菜。',
          actionLabel: '返回餐厅',
          onAction: () => Navigator.pop(context),
        ),
      );
    }
    final preview = widget.previewDish;
    final package = preview == null ? dish.package : widget.previewPackage;
    final price = preview == null ? dish.price : 0.0;
    final note = preview == null ? dish.note : preview.note;
    final currency = preview == null ? dish.currency : widget.previewCurrency;
    final scheme = Theme.of(context).colorScheme;
    final coverDishId = preview == null
        ? MenuScope.of(context).data.restaurants
              .firstWhere((restaurant) => restaurant.id == widget.restaurantId)
              .coverDishId
        : null;
    final isCover = dish.history.any(
      (entry) => entry.dish.dishId == coverDishId,
    );
    final coverSource = dish.history
        .where((entry) => entry.dish.isDish && entry.dish.imagePaths.isNotEmpty)
        .firstOrNull;
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        titleSpacing: 0,
        title: MenuScrollTitle(
          child: Text(dish.name.isEmpty ? '菜品详情' : dish.name),
        ),
        actions: [
          if (dish.history.length == 1)
            IconButton(
              tooltip: '编辑菜品',
              onPressed: () =>
                  _editDish(dish.history.single, followEditedDish: true),
              icon: const MenuIcon(Icons.edit_outlined),
            ),
          if (preview == null && (coverSource != null || isCover))
            MenuPopupButton<String>(
              tooltip: '菜品操作',
              enabled: !_savingCover,
              onSelected: (_) async {
                setState(() => _savingCover = true);
                await setRestaurantCover(
                  context,
                  widget.restaurantId,
                  isCover ? null : coverSource!.dish.dishId,
                );
                if (mounted) setState(() => _savingCover = false);
              },
              itemBuilder: (_) => [
                MenuPopupItem(
                  value: 'cover',
                  icon: isCover ? Icons.close : Icons.image_outlined,
                  child: Text(isCover ? '取消设为封面' : '设为餐厅封面'),
                ),
              ],
            ),
        ],
        leading: IconButton(
          tooltip: '返回',
          onPressed: () => Navigator.pop(context),
          icon: const MenuIcon(Icons.arrow_back),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            primary: true,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              if (paths.isNotEmpty) ...[
                LayoutBuilder(
                  builder: (context, constraints) => ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      height: math.min(320, constraints.maxWidth / 1.25),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          PageView.builder(
                            controller: _photos,
                            itemCount: paths.length,
                            onPageChanged: (index) =>
                                setState(() => _photo = index),
                            itemBuilder: (_, index) => GestureDetector(
                              onTap: () => showPhotoViewer(
                                context,
                                paths,
                                index,
                                title: dish.name,
                                heroTagForIndex: (i) => (this, i),
                                onReturnIndex: (i) {
                                  setState(() => _photo = i);
                                  _photos.jumpToPage(i);
                                },
                              ),
                              child: Hero(
                                tag: (this, index),
                                child: LocalPhoto(path: paths[index]),
                              ),
                            ),
                          ),
                          if (paths.length > 1)
                            Positioned(
                              right: 12,
                              bottom: 12,
                              child: PhotoPageIndicator(
                                index: _photo,
                                count: paths.length,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
              if (price > 0 || (note.isEmpty && package != null))
                Text(
                  [
                    if (price > 0) '${currency.symbol}${money(price)}',
                    if (note.isEmpty && package != null)
                      visitPackageLabel(package, currency: currency),
                  ].join(' · '),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: scheme.primary,
                  ),
                ),
              if (note.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    note,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.6,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              if (dish.history.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  dish.history.length > 1
                      ? '吃过的记录（${dish.history.length}）'
                      : '吃过的记录',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                for (final entry in dish.history)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      dayLabel(entry.visit.date),
                      style: const TextStyle(fontSize: 14),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (dish.history.length > 1)
                          IconButton(
                            tooltip: '编辑这条菜品记录',
                            onPressed: () => _editDish(entry),
                            icon: const MenuIcon(Icons.edit_outlined, size: 20),
                          ),
                        const MenuIcon(Icons.chevron_right, size: 18),
                      ],
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => VisitDetailPage(
                          restaurantId: widget.restaurantId,
                          visitId: entry.visit.id,
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
