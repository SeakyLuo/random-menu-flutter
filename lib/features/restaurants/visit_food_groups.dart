import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import '../../core/models.dart';
import '../../ui/menu_field_label.dart';
import '../../ui/menu_icon.dart';
import '../../ui/menu_popup.dart';
import '../../ui/menu_tag.dart';
import '../../ui/widgets.dart';
import 'visit_dish_editor_row.dart';

class VisitFoodGroups extends StatefulWidget {
  const VisitFoodGroups({
    super.key,
    required this.items,
    this.currency = MenuCurrency.cny,
    required this.packages,
    required this.onEdit,
    required this.onRemove,
    required this.onReorder,
    required this.onMove,
    required this.onMerge,
    required this.onEditPackage,
    required this.onRemovePackage,
    required this.onAdd,
    required this.onHistory,
    required this.onPhotos,
  });

  final List<VisitDish> items;
  final MenuCurrency currency;
  final List<VisitPackage> packages;
  final ValueChanged<VisitDish> onEdit;
  final ValueChanged<VisitDish> onRemove;
  final void Function(String?, int, int) onReorder;
  final void Function(VisitDish, String?, int) onMove;
  final void Function(VisitDish source, VisitDish target) onMerge;
  final ValueChanged<VisitPackage> onEditPackage;
  final ValueChanged<VisitPackage> onRemovePackage;
  final ValueChanged<String?> onAdd;
  final ValueChanged<String?>? onHistory;
  final ValueChanged<String?> onPhotos;

  @override
  State<VisitFoodGroups> createState() => _VisitFoodGroupsState();
}

enum _FoodDrop { before, after, merge, intoGroup }

typedef _Drop = ({String? packageId, VisitDish? target, _FoodDrop action});

class _VisitFoodGroupsState extends State<VisitFoodGroups> {
  late final _scroller = EdgeDraggingAutoScroller(
    Scrollable.of(context),
    velocityScalar: 50,
    onScrollViewScrolled: _refreshDrop,
  );
  VisitDish? _dragging;
  Rect _feedbackRect = Rect.zero;
  Offset _dragAnchor = Offset.zero;
  _Drop? _drop;
  _Drop? _acceptedDrop;
  final _rowKeys = Map<VisitDish, GlobalKey>.identity();
  final _headerKeys = <String?, GlobalKey>{};

  @override
  void didUpdateWidget(covariant VisitFoodGroups oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.packages, widget.packages)) {
      final packageIds = {for (final package in widget.packages) package.id};
      _headerKeys.removeWhere(
        (id, _) => id != null && !packageIds.contains(id),
      );
    }
    if (identical(oldWidget.items, widget.items)) return;
    final current = Set<VisitDish>.identity()..addAll(widget.items);
    _rowKeys.removeWhere((dish, _) => !current.contains(dish));
  }

  @override
  void dispose() {
    if (_dragging != null) _scroller.stopAutoScroll();
    super.dispose();
  }

  Offset _startDrag(VisitDish dish, Offset pointer) {
    final box =
        _rowKeys[dish]!.currentContext!.findRenderObject()! as RenderBox;
    _scroller.stopAutoScroll();
    setState(() {
      _dragging = dish;
      _feedbackRect = box.localToGlobal(Offset.zero) & box.size;
      _dragAnchor = pointer - _feedbackRect.topLeft;
    });
    return _dragAnchor;
  }

  Rect? _bounds(GlobalKey? key) {
    final box = key?.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  _Drop? _findDrop(VisitDish source, Rect proxy) {
    final pointer = proxy.topLeft + _dragAnchor;
    for (final entry in _headerKeys.entries) {
      if (entry.key != source.packageId &&
          (_bounds(entry.value)?.contains(pointer) ?? false)) {
        return (
          packageId: entry.key,
          target: null,
          action: _FoodDrop.intoGroup,
        );
      }
    }
    final center = proxy.center;
    for (final target in widget.items) {
      if (identical(target, source)) continue;
      final bounds = _bounds(_rowKeys[target]);
      if (bounds == null || !bounds.contains(center)) continue;
      final overlap = proxy.intersect(bounds).height;
      final nearCenter =
          (center.dy - bounds.center.dy).abs() < bounds.height * .28;
      if (source.packageId == target.packageId &&
          source.isDish &&
          target.isDish &&
          nearCenter &&
          overlap >= math.min(proxy.height, bounds.height) * .7) {
        return (
          packageId: target.packageId,
          target: target,
          action: _FoodDrop.merge,
        );
      }
      return (
        packageId: target.packageId,
        target: target,
        action: center.dy < bounds.center.dy
            ? _FoodDrop.before
            : _FoodDrop.after,
      );
    }
    return null;
  }

  void _refreshDrop() {
    final source = _dragging;
    if (!mounted || source == null) return;
    final drop = _findDrop(source, _feedbackRect);
    if (_drop != drop) setState(() => _drop = drop);
  }

  void _updateDrag(DragUpdateDetails details) {
    _feedbackRect = _feedbackRect.shift(Offset(0, details.delta.dy));
    _refreshDrop();
    _scroller.startAutoScrollIfNecessary(_feedbackRect);
  }

  void _endDrag() {
    _scroller.stopAutoScroll();
    if (!mounted) return;
    setState(() {
      _dragging = null;
      _drop = null;
      _acceptedDrop = null;
    });
  }

  void _completeDrop(VisitDish source) {
    final drop = _acceptedDrop;
    _endDrag();
    if (!mounted || drop == null) return;
    // Wait for Flutter to unmount the drag feedback before changing the list
    // or opening the merge editor.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _applyDrop(source, drop);
    });
  }

  void _applyDrop(VisitDish source, _Drop drop) {
    final (:packageId, :target, :action) = drop;
    if (!widget.items.contains(source)) return;
    final group = widget.items
        .where((dish) => dish.packageId == packageId)
        .toList();
    final targetIndex = target == null ? group.length : group.indexOf(target);
    if (targetIndex < 0) return;
    if (action == _FoodDrop.merge) {
      widget.onMerge(source, target!);
      return;
    }
    final insertion = targetIndex + (action == _FoodDrop.after ? 1 : 0);
    if (source.packageId != packageId) {
      widget.onMove(source, packageId, insertion);
      return;
    }
    final from = group.indexOf(source);
    final to = insertion > from ? insertion - 1 : insertion;
    if (from != to) widget.onReorder(source.packageId, from, to);
  }

  void _accept(DragTargetDetails<VisitDish> details) {
    _acceptedDrop = _findDrop(
      details.data,
      details.offset & _feedbackRect.size,
    );
  }

  Widget _groupHeader(String? packageId, Widget child) {
    final active =
        _drop?.action == _FoodDrop.intoGroup && _drop?.packageId == packageId;
    return DragTarget<VisitDish>(
      onWillAcceptWithDetails: (details) => identical(details.data, _dragging),
      onAcceptWithDetails: _accept,
      builder: (context, candidates, rejected) => DecoratedBox(
        key: _headerKeys.putIfAbsent(packageId, GlobalKey.new),
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: active
              ? Border.all(
                  color: Theme.of(context).colorScheme.primary,
                  width: 2,
                )
              : null,
        ),
        child: child,
      ),
    );
  }

  Widget rows(List<VisitDish> dishes, VisitPackage? package) {
    final indices = {
      for (final (index, dish) in dishes.indexed) ObjectKey(dish): index,
    };
    return SliverList.builder(
      key: ValueKey(package?.id),
      itemCount: dishes.length,
      findChildIndexCallback: (key) => indices[key],
      itemBuilder: (context, index) {
        final dish = dishes[index];
        final dragHandle = Semantics(
          label: '拖动${dish.name.isEmpty ? '菜品' : dish.name}',
          child: const SizedBox(
            width: 36,
            height: 80,
            child: Center(child: MenuIcon(Icons.drag_indicator, size: 20)),
          ),
        );
        Widget row(Widget handle) => VisitDishEditorRow(
          dish: dish,
          currency: widget.currency,
          package: package,
          dragHandle: handle,
          onEdit: () => widget.onEdit(dish),
          onRemove: () => widget.onRemove(dish),
        );
        final colors = Theme.of(context).colorScheme;
        final labels = WidgetsLocalizations.of(context);
        void moveTo(int position) =>
            widget.onReorder(package?.id, index, position);
        final action = identical(_drop?.target, dish) ? _drop?.action : null;
        return _KeepDraggedDish(
          key: ObjectKey(dish),
          dragging: identical(_dragging, dish),
          child: Semantics(
            container: true,
            customSemanticsActions: {
              if (index > 0) ...{
                CustomSemanticsAction(label: labels.reorderItemToStart): () =>
                    moveTo(0),
                CustomSemanticsAction(label: labels.reorderItemUp): () =>
                    moveTo(index - 1),
              },
              if (index < dishes.length - 1) ...{
                CustomSemanticsAction(label: labels.reorderItemDown): () =>
                    moveTo(index + 1),
                CustomSemanticsAction(label: labels.reorderItemToEnd): () =>
                    moveTo(dishes.length - 1),
              },
            },
            child: DragTarget<VisitDish>(
              onWillAcceptWithDetails: (details) =>
                  identical(details.data, _dragging),
              onAcceptWithDetails: _accept,
              builder: (context, candidates, rejected) => Stack(
                key: _rowKeys.putIfAbsent(dish, GlobalKey.new),
                clipBehavior: Clip.none,
                children: [
                  Opacity(
                    opacity: identical(_dragging, dish) ? .3 : 1,
                    child: row(
                      Draggable<VisitDish>(
                        data: dish,
                        axis: Axis.vertical,
                        affinity: Axis.vertical,
                        maxSimultaneousDrags: _dragging == null ? 1 : 0,
                        dragAnchorStrategy: (_, _, pointer) =>
                            _startDrag(dish, pointer),
                        onDragUpdate: _updateDrag,
                        onDragCompleted: () => _completeDrop(dish),
                        onDraggableCanceled: (_, _) => _endDrag(),
                        feedback: Builder(
                          builder: (context) => SizedBox.fromSize(
                            size: _feedbackRect.size,
                            child: Material(
                              color: Colors.transparent,
                              child: Opacity(
                                opacity: .5,
                                child: row(const SizedBox(width: 36)),
                              ),
                            ),
                          ),
                        ),
                        child: dragHandle,
                      ),
                    ),
                  ),
                  if (action == _FoodDrop.merge)
                    Positioned.fill(
                      left: -8,
                      right: -8,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(color: colors.primary, width: 2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(child: MenuTag('松手合并', selected: true)),
                        ),
                      ),
                    )
                  else if (action != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: action == _FoodDrop.before ? 0 : null,
                      bottom: action == _FoodDrop.after ? 0 : null,
                      child: IgnorePointer(
                        child: ColoredBox(
                          color: colors.primary,
                          child: const SizedBox(height: 2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final grouped = <String?, List<VisitDish>>{};
    for (final dish in widget.items) {
      (grouped[dish.packageId] ??= []).add(dish);
    }
    final singles = grouped[null] ?? [];
    final onHistory = widget.onHistory;
    return SliverMainAxisGroup(
      slivers: [
        for (final package in widget.packages) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: _groupHeader(
                package.id,
                _PackageHeader(
                  package: package,
                  currency: widget.currency,
                  count: grouped[package.id]?.length ?? 0,
                  onEdit: () => widget.onEditPackage(package),
                  onRemove: () => widget.onRemovePackage(package),
                  addMenu: VisitAddFoodMenu(
                    compact: true,
                    inPackage: true,
                    onAdd: () => widget.onAdd(package.id),
                    onHistory: onHistory == null
                        ? null
                        : () => onHistory(package.id),
                    onPhotos: () => widget.onPhotos(package.id),
                  ),
                ),
              ),
            ),
          ),
          rows(grouped[package.id] ?? [], package),
        ],
        if (widget.packages.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _groupHeader(
                null,
                MenuFieldLabel(
                  '单点 · ${singles.length} 道',
                  minHeight: 44,
                  bottomSpacing: 0,
                  trailing: VisitAddFoodMenu(
                    compact: true,
                    onAdd: () => widget.onAdd(null),
                    onHistory: onHistory == null ? null : () => onHistory(null),
                    onPhotos: () => widget.onPhotos(null),
                  ),
                ),
              ),
            ),
          ),
        rows(singles, null),
      ],
    );
  }
}

class _KeepDraggedDish extends StatefulWidget {
  const _KeepDraggedDish({
    super.key,
    required this.dragging,
    required this.child,
  });

  final bool dragging;
  final Widget child;

  @override
  State<_KeepDraggedDish> createState() => _KeepDraggedDishState();
}

class _KeepDraggedDishState extends State<_KeepDraggedDish>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => widget.dragging;

  @override
  void didUpdateWidget(covariant _KeepDraggedDish oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dragging != widget.dragging) updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _PackageHeader extends StatelessWidget {
  const _PackageHeader({
    required this.package,
    required this.currency,
    required this.count,
    required this.onEdit,
    required this.onRemove,
    required this.addMenu,
  });

  final VisitPackage package;
  final MenuCurrency currency;
  final int count;
  final VoidCallback onEdit, onRemove;
  final Widget addMenu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.inputDecorationTheme.fillColor,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 6, 4),
          child: Column(
            children: [
              Row(
                children: [
                  const MenuTag('套餐', compact: true, selected: true),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      package.name,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  MenuPopupButton<String>(
                    tooltip: '套餐操作',
                    buttonBuilder: (open) => IconButton(
                      tooltip: '套餐操作',
                      onPressed: open,
                      constraints: const BoxConstraints.tightFor(
                        width: 32,
                        height: 32,
                      ),
                      padding: EdgeInsets.zero,
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const MenuIcon(Icons.more_horiz, size: 20),
                    ),
                    onSelected: (action) =>
                        action == 'edit' ? onEdit() : onRemove(),
                    itemBuilder: (_) => const [
                      MenuPopupItem(
                        value: 'edit',
                        icon: Icons.edit_outlined,
                        child: Text('编辑套餐'),
                      ),
                      MenuPopupItem(
                        value: 'remove',
                        icon: Icons.delete_outline,
                        destructive: true,
                        child: Text('解除套餐'),
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                children: [
                  Text(
                    '${currency.symbol}${money(package.totalPrice)}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '$count 道菜',
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  addMenu,
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class VisitAddFoodMenu extends StatelessWidget {
  const VisitAddFoodMenu({
    super.key,
    required this.onAdd,
    required this.onPhotos,
    this.onHistory,
    this.onAddPackage,
    this.onSharedPhoto,
    this.compact = false,
    this.inPackage = false,
  });

  final VoidCallback onAdd, onPhotos;
  final VoidCallback? onHistory, onAddPackage, onSharedPhoto;
  final bool compact, inPackage;

  @override
  Widget build(BuildContext context) => MenuPopupButton<VoidCallback>(
    tooltip: compact ? '添加菜品' : '添加消费明细',
    buttonBuilder: (open) => compact
        ? TextButton.icon(
            onPressed: open,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 32),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            icon: const MenuIcon(Icons.add, size: 15),
            label: const Text('菜品'),
          )
        : IconButton(
            tooltip: '添加消费明细',
            onPressed: open,
            icon: const MenuIcon(Icons.add, size: 20),
          ),
    onSelected: (action) => action(),
    itemBuilder: (_) => [
      MenuPopupItem(
        value: onAdd,
        icon: Icons.add,
        child: Text(inPackage ? '添加菜品' : '添加单点'),
      ),
      MenuPopupItem(
        value: onPhotos,
        icon: Icons.image_outlined,
        child: const Text('从图片添加'),
      ),
      if (onHistory case final action?)
        MenuPopupItem(
          value: action,
          icon: Icons.history,
          child: const Text('从历史添加'),
        ),
      if (onAddPackage case final action?)
        MenuPopupItem(
          value: action,
          icon: Icons.receipt_long_outlined,
          child: const Text('添加套餐'),
        ),
      if (onSharedPhoto case final action?)
        MenuPopupItem(
          value: action,
          icon: Icons.collections_outlined,
          child: const Text('多道菜共用照片'),
        ),
    ],
  );
}
