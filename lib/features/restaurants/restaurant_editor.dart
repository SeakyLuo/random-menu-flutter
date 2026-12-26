import '../../ui/menu_popup.dart';
import '../../ui/menu_icon.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../../core/menu_store.dart';
import '../../core/models.dart';
import '../../core/record_conflicts.dart';
import '../../core/tag_path.dart';
import '../../ui/widgets.dart';
import '../../ui/menu_field_label.dart';
import 'restaurant_address_fields.dart';
import 'restaurant_gps_editor.dart';
import 'restaurant_categories_page.dart';
import '../../ui/hierarchical_tag_input.dart';
import 'restaurant_record_draft.dart';
import 'restaurant_record_section.dart';
import 'restaurant_entries.dart';
import 'visit_detail_page.dart';
import 'restaurant_visit_editor.dart';
import 'visit_dish_editor.dart';
import 'visit_photo_picker.dart';
import 'restaurant_quick_create.dart';

final _activePhotoRecords = <String>{};

Future<void> addRestaurantRecordsFromPhotos(
  BuildContext context,
  Restaurant restaurant,
) async {
  if (!_activePhotoRecords.add(restaurant.id)) return;
  final store = MenuScope.of(context);
  try {
    await performAction(context, () async {
      final paths = await store.photos.pick(readLocation: true);
      if (paths.isEmpty) return;
      final selections = paths.toSet();
      try {
        final current = store.data.restaurants.firstWhere(
          (entry) => entry.id == restaurant.id,
        );
        final draft = await buildRestaurantFromPhotos(
          paths,
          existingAddresses: current.addressEntries,
        );
        if (!context.mounted) return;
        if (draft.missingDates) {
          showToast(context, '部分照片没有拍摄时间，请核对消费日期');
        }
        if (draft.records.length == 1) {
          await editImportedRestaurantVisit(
            context,
            current,
            draft.records.single,
            draft.addresses,
            selections.addAll,
          );
        } else {
          await editRestaurant(
            context,
            restaurant: current,
            initialAddresses: draft.addresses,
            initialRecords: draft.records,
          );
        }
      } finally {
        await Future.wait(selections.map(store.photos.releaseSelection));
      }
    });
  } finally {
    _activePhotoRecords.remove(restaurant.id);
  }
}

Future<bool> editRestaurant(
  BuildContext context, {
  Restaurant? restaurant,
  List<RestaurantAddress> initialAddresses = const [],
  List<Visit> initialRecords = const [],
}) async {
  final photos = MenuScope.of(context).photos;
  final selections = <String>{};
  try {
    return await Navigator.push<bool>(
          context,
          MaterialPageRoute<bool>(
            builder: (_) => _RestaurantEditor(
              restaurant: restaurant,
              initialAddresses: initialAddresses,
              initialRecords: initialRecords,
              onPhotosSelected: selections.addAll,
            ),
          ),
        ) ==
        true;
  } finally {
    await Future.wait(selections.map(photos.releaseSelection));
  }
}

class _RestaurantEditor extends StatefulWidget {
  const _RestaurantEditor({
    this.restaurant,
    required this.initialAddresses,
    required this.initialRecords,
    required this.onPhotosSelected,
  });
  final Restaurant? restaurant;
  final List<RestaurantAddress> initialAddresses;
  final List<Visit> initialRecords;
  final ValueChanged<List<String>> onPhotosSelected;
  @override
  State<_RestaurantEditor> createState() => _RestaurantEditorState();
}

class _RestaurantEditorState extends State<_RestaurantEditor> {
  final _categoryInput = GlobalKey<HierarchicalTagInputState>();
  bool _hasPendingCategory = false;
  late final name = TextEditingController(text: widget.restaurant?.name ?? '');
  late List<String> categories = [...?widget.restaurant?.categories];
  late final note = TextEditingController(text: widget.restaurant?.note ?? '');
  late List<RestaurantAddress> addresses =
      (widget.restaurant?.addressEntries ?? const <RestaurantAddress>[])
          .map((entry) => RestaurantAddress.fromJson(entry.toJson()))
          .toList();
  final recordDraft = RestaurantRecordDraft([]);
  late final _savedAddresses =
      widget.restaurant?.addressEntries
          .map((address) => RestaurantAddress.fromJson(address.toJson()))
          .toList() ??
      <RestaurantAddress>[];
  late final _detailsBefore = widget.restaurant?.toJson(includeRecords: false);
  bool get _addressesChanged =>
      jsonEncode(addresses.map((a) => a.toJson()).toList()) !=
      jsonEncode(_savedAddresses.map((a) => a.toJson()).toList());
  List<Visit> get _currentRecords => [
    ...recordDraft.records,
    if (widget.restaurant != null)
      ...MenuScope.of(
        context,
      ).data.restaurants.firstWhere((r) => r.id == draftId).records,
  ];

  bool _isSavedRecord(Visit visit) =>
      widget.restaurant != null &&
      !recordDraft.records.any((record) => record.id == visit.id);

  Future<void> _openSavedRecord(
    Future<void> Function(Restaurant restaurant) open,
  ) async {
    final store = MenuScope.of(context);
    final beforeIds = store.data.restaurants
        .firstWhere((r) => r.id == draftId)
        .addressEntries
        .map((address) => address.id)
        .toSet();
    await open(store.data.restaurants.firstWhere((r) => r.id == draftId));
    if (!mounted) return;
    final added = store.data.restaurants
        .firstWhere((r) => r.id == draftId)
        .addressEntries
        .where((address) => !beforeIds.contains(address.id))
        .toList();
    setState(() {
      addresses.addAll(
        added.map((address) => RestaurantAddress.fromJson(address.toJson())),
      );
      _savedAddresses.addAll(
        added.map((address) => RestaurantAddress.fromJson(address.toJson())),
      );
      if (added.isNotEmpty) {
        final detailsBefore = _detailsBefore!;
        detailsBefore['addressEntries'] = _savedAddresses
            .map((address) => address.toJson())
            .toList();
        detailsBefore['addresses'] = _savedAddresses
            .map((address) => address.fullAddress)
            .toList();
      }
    });
  }

  late final draftId = widget.restaurant?.id ?? newId();
  late bool favorite = widget.restaurant?.favorite ?? false;
  late final List<String> _storedCategories = [
    ...?widget.restaurant?.categories,
  ];
  bool saving = false;
  bool picking = false;
  bool get busy => saving || picking;
  bool leaving = false;
  bool get dirty =>
      recordDraft.dirty ||
      _hasPendingCategory ||
      name.text != (widget.restaurant?.name ?? '') ||
      jsonEncode(categories) != jsonEncode(_storedCategories) ||
      note.text != (widget.restaurant?.note ?? '') ||
      favorite != (widget.restaurant?.favorite ?? false) ||
      _addressesChanged;
  @override
  void initState() {
    super.initState();
    _appendPhotoRecords(widget.initialAddresses, widget.initialRecords);
    for (final controller in [name, note]) {
      controller.addListener(changed);
    }
  }

  void changed() => setState(() {});
  @override
  void dispose() {
    for (final controller in [name, note]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> leave() async {
    if (busy) return;
    if (dirty &&
        !await confirmAction(
          context,
          title: '放弃此次编辑？',
          message: '还未保存的修改将丢失。',
          confirmLabel: '放弃修改',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() => leaving = true);
    Navigator.pop(context, false);
  }

  String? _newAddressId;
  bool _addressesExpanded = false;
  int get _visibleAddressCount =>
      addresses.length <= 2 || _addressesExpanded ? addresses.length : 1;

  void addAddress() => setState(() {
    final address = RestaurantAddress(id: newId());
    addresses.add(address);
    _addressesExpanded = true;
    _newAddressId = address.id;
  });

  Future<void> removeAddress(int index) async {
    final address = addresses[index];
    final linked = _currentRecords
        .where((r) => r.addressId == address.id)
        .toList();
    if (linked.isNotEmpty) {
      showToast(context, '此地址有 ${linked.length} 条消费记录，请先修改分店或删除相关记录');
      await editRecord(linked.first);
      return;
    }
    if (address.fullAddress.trim().isNotEmpty &&
        !await confirmAction(
          context,
          title: '移除地址？',
          message: address.fullAddress,
          confirmLabel: '移除',
        )) {
      return;
    }
    if (mounted) setState(() => addresses.removeAt(index));
  }

  void _appendPhotoRecords(
    List<RestaurantAddress> importedAddresses,
    List<Visit> records,
  ) {
    final byAddress = {
      for (final address in addresses) address.fullAddress: address,
    };
    final mapped = {
      for (final address in importedAddresses)
        address.id: byAddress.putIfAbsent(address.fullAddress, () {
          addresses.add(address);
          return address;
        }),
    };
    for (final record in records) {
      final address =
          mapped[record.addressId] ??
          (addresses.length == 1 ? addresses.single : null);
      if (address != null) {
        record.addressId = address.id;
        record.address = address.fullAddress;
      }
    }
    recordDraft.records.addAll(records);
  }

  Future<void> addRecordPhotos() async {
    setState(() => picking = true);
    await performAction(context, () async {
      final paths = await MenuScope.of(context).photos.pick(readLocation: true);
      if (paths.isEmpty) return;
      widget.onPhotosSelected(paths);
      final draft = await buildRestaurantFromPhotos(
        paths,
        existingAddresses: addresses,
      );
      if (!mounted) return;
      setState(() => _appendPhotoRecords(draft.addresses, draft.records));
      if (draft.missingDates) {
        showToast(context, '部分照片没有拍摄时间，请核对消费日期');
      }
      if (draft.records.length == 1) {
        setState(() => picking = false);
        await editRecord(draft.records.single);
      }
    });
    if (mounted) setState(() => picking = false);
  }

  Future<void> editRecord([Visit? visit]) async {
    if (visit == null
        ? widget.restaurant != null && !recordDraft.dirty
        : _isSavedRecord(visit)) {
      await _openSavedRecord(
        (restaurant) => editRestaurantVisit(context, restaurant, visit: visit),
      );
      return;
    }

    final snapshot = Restaurant(
      id: draftId,
      name: name.text.trim(),
      addressEntries: addresses
          .map((entry) => RestaurantAddress.fromJson(entry.toJson()))
          .toList(),
    );
    final result = await Navigator.push<RestaurantVisitDraft>(
      context,
      MaterialPageRoute(
        builder: (_) => RestaurantVisitEditor(
          restaurant: snapshot,
          visit: visit,
          draftOnly: true,
          onPhotosSelected: widget.onPhotosSelected,
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      addresses = result.addresses;
      if (visit == null) {
        recordDraft.records.add(result.visit);
      } else {
        recordDraft.records[recordDraft.records.indexWhere(
              (record) => record.id == visit.id,
            )] =
            result.visit;
      }
    });
  }

  Future<bool> _saveRecordDish(
    Visit before,
    int index,
    VisitDish dish,
    MenuCurrency currency,
  ) async {
    final changes = RestaurantRecordDraft([before]);
    final edited = changes.records.single;
    edited.items[index] = dish;
    edited.currency = currency;
    edited.dishes = edited.items.map((item) => item.name).toList();
    if (edited.autoCost) edited.totalCost = edited.bill.total;
    final store = MenuScope.of(context);
    return performAction(context, () async {
      final prepared = await changes.prepare(store);
      await store.update(MenuWriteScope.visit(draftId, before.id), (data) {
        final restaurant = data.restaurants.firstWhere((r) => r.id == draftId);
        restaurant.records = changes.merge(restaurant.records, prepared);
      });
    }, success: '消费记录已保存');
  }

  Future<void> editRecordDish(Visit visit, int index) async {
    final saved = _isSavedRecord(visit);
    final edited = Visit.fromJson(visit.toJson());
    final dish = await editVisitDish(
      context,
      edited.items[index],
      packages: edited.packages,
      visitPhotos: visitPhotoPaths(edited.items, edited.imagePaths),
      currency: edited.currency,
      onCurrencyChanged: (value) => edited.currency = value,
      restaurantId: saved ? draftId : null,
      suggestionRestaurantId: widget.restaurant?.id,
      visitDate: visit.date,
      visitId: visit.id,
      onSave: !saved
          ? null
          : (dish, currency) => _saveRecordDish(visit, index, dish, currency),
    );
    if (dish == null || !mounted || saved) return;
    edited.items[index] = dish;
    edited.dishes = edited.items.map((item) => item.name).toList();
    if (edited.autoCost) edited.totalCost = edited.bill.total;
    setState(
      () =>
          recordDraft.records[recordDraft.records.indexWhere(
                (record) => record.id == visit.id,
              )] =
              edited,
    );
  }

  Future<void> removeRecord(Visit visit) async {
    if (_isSavedRecord(visit)) {
      await removeRestaurantVisit(context, draftId, visit);
      return;
    }

    if (!await confirmAction(
      context,
      title: '删除消费记录？',
      message: '${dayLabel(visit.date)} 的记录将在保存餐厅后删除。',
      confirmLabel: '删除',
    )) {
      return;
    }
    if (mounted) {
      setState(
        () =>
            recordDraft.records.removeWhere((record) => record.id == visit.id),
      );
    }
  }

  Future<void> editAddressGps(RestaurantAddress address) async {
    final location = await editRestaurantGps(context, address.location);
    if (location == null || !mounted) return;
    setState(() => address.location = location);
  }

  Future<void> save() async {
    if (name.text.trim().isEmpty) {
      showToast(context, '请填写餐厅名称');
      return;
    }
    if (!validateRestaurantAddresses(context, addresses)) {
      setState(() => _addressesExpanded = true);
      return;
    }
    final recordsChanged = recordDraft.dirty;
    if (recordsChanged) {
      for (final visit in recordDraft.records) {
        if (!recordDraft.changed(visit)) continue;
        if (visit.address.isEmpty && addresses.length == 1) {
          visit.addressId = addresses.single.id;
          visit.address = addresses.single.fullAddress;
        }
        if (visit.address.isEmpty) {
          showToast(context, '请补充 ${dayLabel(visit.date)} 的消费分店');
          await editRecord(visit);
          return;
        }
      }
    }
    if (_categoryInput.currentState?.commitPending() == false) return;
    setState(() => saving = true);
    final store = MenuScope.of(context);
    final savedId = draftId;
    final success = await performAction(context, () async {
      if (widget.restaurant != null && !recordsChanged) {
        await store.updateRestaurantDetails(
          before: {..._detailsBefore!, 'categories': _storedCategories},
          details: Restaurant(
            id: savedId,
            name: name.text.trim(),
            categories: [...categories],
            note: note.text.trim(),
            link: widget.restaurant!.link,
            favorite: favorite,
            addressEntries: addresses,
          ),
          updateFavorite: favorite != widget.restaurant!.favorite,
        );
        return;
      }
      final preparedRecords = recordsChanged
          ? await recordDraft.prepare(store)
          : const <Visit>[];
      await store.update(MenuWriteScope.restaurant(savedId), (draft) {
        final existing = widget.restaurant;
        final restaurant = existing == null
            ? Restaurant(id: savedId, name: name.text.trim())
            : draft.restaurants.firstWhere((r) => r.id == savedId);
        final updateFavorite =
            existing == null || favorite != existing.favorite;
        if (existing != null) {
          requireUnchangedRecord(
            {..._detailsBefore!, 'categories': _storedCategories},
            restaurant.toJson(includeRecords: false),
            ignored: {'coverDishId', if (!updateFavorite) 'favorite'},
          );
        }
        final records = recordsChanged
            ? recordDraft.merge(restaurant.records, preparedRecords)
            : restaurant.records;
        if (records.any(
          (v) =>
              v.addressId.isNotEmpty &&
              !addresses.any((a) => a.id == v.addressId),
        )) {
          throw StateError('已有消费记录使用这个地址，请保留该分店');
        }
        final addressText = {
          for (final address in addresses) address.id: address.fullAddress,
        };
        for (final record in records) {
          if (record.addressId.isNotEmpty) {
            record.address = addressText[record.addressId]!;
          }
        }
        restaurant.records = records;
        restaurant.name = name.text.trim();
        restaurant.categories = [...categories];
        draft.restaurantCategories = {
          ...draft.restaurantCategories,
          for (final category in categories) ...tagPathPrefixes(category),
        }.toList();
        restaurant.note = note.text.trim();
        if (updateFavorite) restaurant.favorite = favorite;
        restaurant.addressEntries = addresses;
        restaurant.addresses = addresses.map((a) => a.fullAddress).toList();
        if (existing == null) draft.restaurants.add(restaurant);
      });
    });
    if (!mounted) return;
    if (success) {
      showToast(context, '餐厅已保存');
      setState(() => leaving = true);
      Navigator.pop(context, true);
    } else {
      setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: leaving || (!dirty && !busy),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) leave();
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          title: MenuScrollTitle(
            child: Text(widget.restaurant == null ? '添加餐厅' : '编辑餐厅'),
          ),
          leading: IconButton(
            tooltip: '返回',
            onPressed: busy ? null : leave,
            icon: const MenuIcon(Icons.arrow_back),
          ),
          actions: [
            IconButton(
              tooltip: favorite ? '取消收藏' : '收藏',
              isSelected: favorite,
              onPressed: busy
                  ? null
                  : () => setState(() => favorite = !favorite),
              icon: MenuIcon(
                favorite ? Icons.favorite : Icons.favorite_border,
                size: 23,
                color: favorite
                    ? const Color(0xffef4762)
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: busy ? null : save,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (saving) ...[
                          const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          saving ? '保存中…' : '保存餐厅',
                          style: const TextStyle(fontSize: 15),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        body: AbsorbPointer(
          absorbing: busy,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                primary: true,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                children: [
                  const MenuFieldLabel(
                    '餐厅名称',
                    isRequired: true,
                    minHeight: 44,
                    bottomSpacing: 4,
                  ),
                  TextField(
                    controller: name,
                    style: const TextStyle(fontSize: 15),
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(hintText: '记下一家值得再去的店'),
                  ),
                  const SizedBox(height: 16),
                  HierarchicalTagInput(
                    key: _categoryInput,
                    label: '菜系',
                    selected: categories,
                    limit: 10,
                    allowCreate: true,
                    keepSuggestionOrder: true,
                    showSuggestionsWhenEmpty: true,
                    choices: restaurantCategorySuggestions(
                      MenuScope.of(context).data,
                    ),
                    busy: busy,
                    onChanged: (value) => setState(() => categories = value),
                    onPendingChanged: (pending) =>
                        setState(() => _hasPendingCategory = pending),
                  ),
                  const SizedBox(height: 16),
                  MenuFieldLabel(
                    '地址',
                    minHeight: 44,
                    bottomSpacing: 4,
                    icon: Icons.place_outlined,
                    trailing: IconButton(
                      tooltip: '添加地址',
                      constraints: const BoxConstraints.tightFor(
                        width: 44,
                        height: 44,
                      ),
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: addAddress,
                      icon: const MenuIcon(Icons.add, size: 20),
                    ),
                  ),
                  for (var i = 0; i < _visibleAddressCount; i++)
                    Padding(
                      key: ValueKey(addresses[i].id),
                      padding: EdgeInsets.only(
                        bottom: i == _visibleAddressCount - 1 ? 0 : 12,
                      ),
                      child: RestaurantAddressFields(
                        address: addresses[i],
                        autofocus: addresses[i].id == _newAddressId,
                        onChanged: (address) => setState(() {
                          addresses[i] = address;
                          for (final record in recordDraft.records) {
                            if (record.addressId == address.id) {
                              record.address = address.fullAddress;
                            }
                          }
                        }),
                        trailing: MenuPopupButton<String>(
                          icon: const MenuIcon(Icons.more_horiz),
                          tooltip: '地址操作',
                          onSelected: (value) {
                            switch (value) {
                              case 'gps':
                                editAddressGps(addresses[i]);
                              case 'delete':
                                removeAddress(i);
                            }
                          },
                          itemBuilder: (_) => [
                            const MenuPopupItem(
                              icon: Icons.place_outlined,
                              value: 'gps',
                              child: Text('修改 GPS'),
                            ),
                            const MenuPopupItem(
                              icon: Icons.delete_outline,
                              destructive: true,
                              value: 'delete',
                              child: Text('移除地址'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (addresses.length > 2)
                    Align(
                      alignment: Alignment.center,
                      child: TextButton(
                        onPressed: () {
                          FocusScope.of(context).unfocus();
                          setState(
                            () => _addressesExpanded = !_addressesExpanded,
                          );
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _addressesExpanded
                                  ? '收起地址'
                                  : '查看剩余 ${addresses.length - 1} 个地址',
                            ),
                            const SizedBox(width: 6),
                            AnimatedRotation(
                              turns: _addressesExpanded ? .5 : 0,
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 200),
                              curve: Curves.easeInOutCubic,
                              child: const MenuIcon(
                                Icons.expand_more,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  const MenuFieldLabel(
                    '评价',
                    icon: Icons.edit_note,
                    minHeight: 44,
                    bottomSpacing: 4,
                  ),
                  TextField(
                    controller: note,
                    style: const TextStyle(fontSize: 15, height: 1.6),
                    minLines: 3,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      hintText: '口味、推荐理由或需要注意的事',
                    ),
                  ),
                  const SizedBox(height: 16),
                  RestaurantRecordSection(
                    records: _currentRecords,
                    onAdd: () => editRecord(),
                    onPhotos: addRecordPhotos,
                    onEdit: editRecord,
                    onDish: editRecordDish,
                    onRemove: removeRecord,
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
