part of 'restaurant_visit_editor.dart';

extension _RestaurantVisitEditorForm on _RestaurantVisitEditorState {
  Widget _selectionField(
    BuildContext context, {
    required String text,
    required VoidCallback? onTap,
    bool isEmpty = false,
  }) => Material(
    type: MaterialType.transparency,
    child: InkWell(
      borderRadius: BorderRadius.circular(11),
      onTap: onTap,
      child: InputDecorator(
        decoration: const InputDecoration(),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  color: isEmpty
                      ? Theme.of(context).colorScheme.onSurfaceVariant
                      : Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 8),
              const MenuIcon(Icons.chevron_right, size: 18),
            ],
          ],
        ),
      ),
    ),
  );

  Widget _buildEditor(BuildContext context) {
    final canSharePhoto = items.where((item) => item.isDish).skip(1).isNotEmpty;
    final canAddHistory = historyDishes.isNotEmpty;
    final lastMealByCompanion = <String, DateTime>{};
    final visits = MenuScope.of(
      context,
    ).data.restaurants.expand((restaurant) => restaurant.records);
    for (final visit in visits) {
      for (final companion in visit.companions) {
        lastMealByCompanion.update(
          companion,
          (lastMeal) => visit.date.isAfter(lastMeal) ? visit.date : lastMeal,
          ifAbsent: () => visit.date,
        );
      }
    }
    final allPeople = lastMealByCompanion.keys.toList()
      ..sort((a, b) {
        final recency = lastMealByCompanion[b]!.compareTo(
          lastMealByCompanion[a]!,
        );
        return recency == 0 ? a.compareTo(b) : recency;
      });
    return PopScope(
      canPop: leaving || (!dirty && !busy),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) leave();
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          title: MenuScrollTitle(
            child: Text(widget.visit == null ? '添加消费记录' : '编辑消费记录'),
          ),
          leading: IconButton(
            tooltip: '返回',
            onPressed: busy ? null : leave,
            icon: const MenuIcon(Icons.arrow_back),
          ),
        ),
        bottomNavigationBar: FixedPageActions(
          maxWidth: 560,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          children: [
            Expanded(
              child: FilledButton(
                onPressed: busy || (widget.visit == null && !dirty)
                    ? null
                    : save,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (saving) ...[
                      const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      saving
                          ? '保存中…'
                          : widget.draftOnly && widget.onSaveDraft == null
                          ? '完成'
                          : '保存记录',
                      style: const TextStyle(fontSize: 15),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        body: AbsorbPointer(
          absorbing: busy,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: CustomScrollView(
                primary: true,
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        SliverList.list(
                          children: [
                            const MenuFieldLabel(
                              '用餐时间',
                              icon: Icons.calendar_month_outlined,
                              minHeight: 44,
                              bottomSpacing: 4,
                            ),
                            _selectionField(
                              context,
                              text:
                                  '${dayLabel(date)} ${TimeOfDay.fromDateTime(date).format(context)}',
                              onTap: selectDate,
                            ),
                            const SizedBox(height: 16),
                            MenuFieldLabel(
                              '用餐分店',
                              icon: Icons.place_outlined,
                              minHeight: 44,
                              bottomSpacing: 4,
                              trailing: IconButton(
                                tooltip: '添加地址',
                                constraints: const BoxConstraints.tightFor(
                                  width: 44,
                                  height: 44,
                                ),
                                style: IconButton.styleFrom(
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: addAddress,
                                icon: const MenuIcon(Icons.add, size: 20),
                              ),
                            ),
                            _selectionField(
                              context,
                              text: address.isEmpty ? '选择本次用餐的分店' : address,
                              isEmpty: address.isEmpty,
                              onTap: availableAddresses.length == 1
                                  ? null
                                  : chooseAddress,
                            ),
                            const SizedBox(height: 16),
                            RestaurantCompanionField(
                              controller: companions,
                              choices: allPeople,
                              selected: selectedCompanions,
                              onSelected: (name) =>
                                  _commitCompanions([name], ''),
                              onRemove: (index) => updateForm(
                                () => selectedCompanions.removeAt(index),
                              ),
                            ),
                            const SizedBox(height: 16),
                            MenuFieldLabel(
                              '总金额',
                              minHeight: 44,
                              bottomSpacing: 4,
                              trailing: MergeSemantics(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => changeAutoCost(!autoCost),
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minHeight: 44,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Checkbox(
                                          value: autoCost,
                                          onChanged: (value) =>
                                              changeAutoCost(value!),
                                          activeColor: Theme.of(
                                            context,
                                          ).colorScheme.primary,
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          visualDensity: VisualDensity.compact,
                                        ),
                                        const Text(
                                          '自动计算',
                                          style: TextStyle(fontSize: 13),
                                        ),
                                        const SizedBox(width: 4),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            TextField(
                              controller: total,
                              style: const TextStyle(fontSize: 15),
                              readOnly: autoCost,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                hintText: '填写实际支付金额',
                                prefixIconConstraints: const BoxConstraints(
                                  minWidth: 0,
                                  minHeight: 0,
                                ),
                                prefixIcon: MenuCurrencyPrefix(
                                  currency: currency,
                                  onChanged: (value) =>
                                      updateForm(() => currency = value),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                        ),
                        VisitCouponSliver(
                          currency: currency,
                          onCurrencyChanged: (value) =>
                              updateForm(() => currency = value),
                          coupons: coupons,
                          subtotal: subtotal,
                          autoCost: autoCost,
                          onChanged: (value) => updateForm(() {
                            coupons = value;
                            recalculate();
                          }),
                        ),
                        SliverList.list(
                          children: [
                            const SizedBox(height: 16),
                            const MenuFieldLabel(
                              '评价',
                              minHeight: 44,
                              bottomSpacing: 4,
                            ),
                            TextField(
                              controller: note,
                              style: const TextStyle(fontSize: 15, height: 1.6),
                              minLines: 3,
                              maxLines: 6,
                              decoration: InputDecoration(
                                hintText: '记下这次用餐的小细节',
                              ),
                            ),
                            const SizedBox(height: 24),
                            RestaurantImages(
                              paths: images,
                              editorStyle: true,
                              label: '环境照片',
                              headerTrailing: MergeSemantics(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => updateForm(
                                    () => isTakeaway = !isTakeaway,
                                  ),
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minHeight: 44,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Checkbox(
                                          value: isTakeaway,
                                          onChanged: (value) => updateForm(
                                            () => isTakeaway = value!,
                                          ),
                                          activeColor: Theme.of(
                                            context,
                                          ).colorScheme.primary,
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          visualDensity: VisualDensity.compact,
                                        ),
                                        const Text(
                                          '外卖',
                                          style: TextStyle(fontSize: 13),
                                        ),
                                        const SizedBox(width: 4),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              onBusyChanged: (value) =>
                                  updateForm(() => picking = value),
                              onChanged: (v) {
                                if (mounted) updateForm(() => images = v);
                              },
                            ),
                            const SizedBox(height: 16),
                            MenuFieldLabel(
                              '消费明细 · ${items.length}',
                              minHeight: 44,
                              bottomSpacing: 4,
                              trailing: VisitAddFoodMenu(
                                onAdd: () => addItem(),
                                onHistory: canAddHistory
                                    ? () => addHistoricalDish()
                                    : null,
                                onPhotos: () => addPhotoItems(),
                                onAddPackage: () => editPackage(),
                                onSharedPhoto: canSharePhoto
                                    ? addSharedPhoto
                                    : null,
                              ),
                            ),
                            if (items.isEmpty && packages.isEmpty)
                              const EmptyStateHint('还没有添加菜品'),
                          ],
                        ),
                        VisitFoodGroups(
                          currency: currency,
                          items: items,
                          packages: packages,
                          onEdit: (dish) => editItem(items.indexOf(dish)),
                          onRemove: removeItem,
                          onReorder: moveGroupItem,
                          onMove: moveItemToGroup,
                          onMerge: mergeItems,
                          onEditPackage: editPackage,
                          onRemovePackage: removePackage,
                          onAdd: (packageId) => addItem(packageId: packageId),
                          onHistory: canAddHistory
                              ? (packageId) =>
                                    addHistoricalDish(packageId: packageId)
                              : null,
                          onPhotos: (packageId) =>
                              addPhotoItems(packageId: packageId),
                        ),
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
