import '../../ui/menu_bottom_sheet.dart';
import '../../ui/menu_action_sheet.dart';
import '../../ui/menu_currency_picker.dart';
import '../../ui/menu_icon.dart';
import '../../ui/menu_field_label.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import '../../core/menu_store.dart';
import '../../core/record_conflicts.dart';
import '../../core/models.dart';
import '../../ui/widgets.dart';
import '../../ui/library_widgets.dart';
import 'restaurant_address_editor.dart';
import 'restaurant_address_sheet.dart';
import 'restaurant_distance.dart';
import 'restaurant_companion_field.dart';
import 'restaurant_images.dart';
import 'visit_dish_editor.dart';
import 'visit_photo_picker.dart';
import 'visit_history_dishes.dart';
import 'visit_coupon_fields.dart';
import 'visit_package_fields.dart';
import 'visit_food_groups.dart';
import 'restaurant_record_draft.dart';
import '../media/media_actions.dart' show LocalPhoto, choosePhotos;
import '../photo_import/import_models.dart';

part 'restaurant_visit_editor_form.dart';
part 'restaurant_visit_editor_foods.dart';
part 'restaurant_visit_editor_shared_photo.dart';

class RestaurantVisitEditor extends StatefulWidget {
  const RestaurantVisitEditor({
    super.key,
    required this.restaurant,
    this.visit,
    this.draftOnly = false,
    this.onPhotosSelected,
    this.onSaveDraft,
  });
  final Restaurant restaurant;
  final Visit? visit;
  final bool draftOnly;
  final ValueChanged<List<String>>? onPhotosSelected;
  final Future<void> Function(RestaurantVisitDraft)? onSaveDraft;
  @override
  State<RestaurantVisitEditor> createState() => _RestaurantVisitEditorState();
}

class _RestaurantVisitEditorState extends State<RestaurantVisitEditor> {
  late final initialDate = widget.visit?.date ?? DateTime.now();
  late DateTime date = initialDate;
  late final total = TextEditingController(
    text: widget.visit == null ? '0' : money(widget.visit!.totalCost),
  );
  final companions = TextEditingController();
  late List<String> selectedCompanions = [...?widget.visit?.companions];
  late final note = TextEditingController(text: widget.visit?.note ?? '');
  late final Visit? _savedVisit = widget.visit == null
      ? null
      : Visit.fromJson(widget.visit!.toJson());
  bool get _independentFoods => widget.visit != null && !widget.draftOnly;
  late List<VisitDish> items =
      widget.visit?.items.map((i) => VisitDish.fromJson(i.toJson())).toList() ??
      [];
  late List<String> images = [...?widget.visit?.imagePaths];
  late List<VisitCoupon> coupons = [...?widget.visit?.coupons];
  late List<VisitPackage> packages = [...?widget.visit?.packages];
  late MenuCurrency currency = widget.visit?.currency ?? MenuCurrency.cny;
  late bool isTakeaway = widget.visit?.isTakeaway ?? false;
  late bool autoCost = widget.visit?.autoCost ?? true;
  late String addressId =
      widget.visit?.addressId ??
      (widget.restaurant.addressEntries.length == 1
          ? widget.restaurant.addressEntries.single.id
          : '');
  late String address =
      widget.visit?.address ??
      (widget.restaurant.addressEntries.length == 1
          ? widget.restaurant.addressEntries.single.fullAddress
          : '');
  late final draftAddresses = widget.restaurant.addressEntries
      .map((entry) => RestaurantAddress.fromJson(entry.toJson()))
      .toList();
  List<RestaurantAddress> get availableAddresses => widget.draftOnly
      ? draftAddresses
      : MenuScope.of(context).data.restaurants
            .firstWhere((r) => r.id == widget.restaurant.id)
            .addressEntries;
  bool saving = false;
  bool picking = false;
  bool foodSaving = false;
  bool get busy => saving || picking || foodSaving;
  bool leaving = false;
  VoidCallback? dismissDishUndo;
  late final _initialFoodsJson = jsonEncode({
    'items': _savedVisit?.items.map((item) => item.toJson()).toList() ?? [],
    'packages':
        _savedVisit?.packages.map((package) => package.toJson()).toList() ?? [],
  });
  bool get dirty =>
      currency != (_savedVisit?.currency ?? MenuCurrency.cny) ||
      date != initialDate ||
      total.text !=
          (_savedVisit == null ? '0' : money(_savedVisit.totalCost)) ||
      !listEquals(people, _savedVisit?.companions ?? const <String>[]) ||
      note.text != (_savedVisit?.note ?? '') ||
      autoCost != (_savedVisit?.autoCost ?? true) ||
      isTakeaway != (_savedVisit?.isTakeaway ?? false) ||
      jsonEncode(coupons.map((c) => c.toJson()).toList()) !=
          jsonEncode(
            _savedVisit?.coupons.map((c) => c.toJson()).toList() ?? [],
          ) ||
      addressId !=
          (_savedVisit?.addressId ??
              (widget.restaurant.addressEntries.length == 1
                  ? widget.restaurant.addressEntries.single.id
                  : '')) ||
      address !=
          (_savedVisit?.address ??
              (widget.restaurant.addressEntries.length == 1
                  ? widget.restaurant.addressEntries.single.fullAddress
                  : '')) ||
      (!_independentFoods &&
          jsonEncode({
                'items': items.map((item) => item.toJson()).toList(),
                'packages': packages
                    .map((package) => package.toJson())
                    .toList(),
              }) !=
              _initialFoodsJson) ||
      jsonEncode(images) != jsonEncode(_savedVisit?.imagePaths ?? []) ||
      (widget.draftOnly &&
          jsonEncode(draftAddresses.map((a) => a.toJson()).toList()) !=
              jsonEncode(
                widget.restaurant.addressEntries
                    .map((a) => a.toJson())
                    .toList(),
              ));
  static final _companionSeparator = RegExp('[,，\n]');

  List<String> _companionNames(Iterable<String> input) =>
      input.map((v) => v.trim()).where((v) => v.isNotEmpty).toList();

  List<String> get people => [
    ...selectedCompanions,
    ..._companionNames(
      companions.text.split(_companionSeparator),
    ).toSet().difference(selectedCompanions.toSet()),
  ];
  double get subtotal => visitSubtotal(items, packages);
  VisitBill get bill => VisitBill(subtotal, coupons);
  @override
  void initState() {
    super.initState();
    companions.addListener(_companionsChanged);
    for (final controller in [total, note]) {
      controller.addListener(changed);
    }
  }

  void changed() => setState(() {});

  void _companionsChanged() {
    final value = companions.value;
    if (value.isComposingRangeValid && !value.composing.isCollapsed) return;
    final parts = value.text.split(_companionSeparator);
    if (parts.length == 1) {
      changed();
      return;
    }
    final pending = parts.removeLast();
    _commitCompanions(parts, pending);
  }

  void _commitCompanions(Iterable<String> names, String pending) {
    final seen = selectedCompanions.toSet();
    selectedCompanions.addAll(_companionNames(names).where(seen.add));
    companions.value = TextEditingValue(
      text: pending,
      selection: TextSelection.collapsed(offset: pending.length),
    );
  }

  @override
  void dispose() {
    dismissDishUndo?.call();
    total.dispose();
    companions.dispose();
    note.dispose();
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
    dismissDishUndo?.call();
    setState(() => leaving = true);
    Navigator.pop(context);
  }

  Future<void> selectDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (selected == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(date),
    );
    if (time == null || !mounted) return;
    setState(
      () => date = DateTime(
        selected.year,
        selected.month,
        selected.day,
        time.hour,
        time.minute,
      ),
    );
  }

  Future<void> addAddress() async {
    final store = MenuScope.of(context);
    final entry = await editRestaurantAddress(context);
    if (entry == null || !mounted) return;
    final existing = matchRestaurantAddress(
      availableAddresses,
      fullAddress: entry.fullAddress,
      location: entry.location,
    );
    if (existing != null) {
      setState(() {
        addressId = existing.id;
        address = existing.fullAddress;
      });
      showToast(context, '已选用已有分店');
      return;
    }
    if (widget.draftOnly) {
      setState(() {
        draftAddresses.add(entry);
        addressId = entry.id;
        address = entry.fullAddress;
      });
      return;
    }
    final success = await performAction(
      context,
      () => store.update(MenuWriteScope.restaurant(widget.restaurant.id), (
        draft,
      ) {
        final r = draft.restaurants.firstWhere(
          (r) => r.id == widget.restaurant.id,
        );
        r.addressEntries.add(entry);
        r.addresses = r.addressEntries.map((a) => a.fullAddress).toList();
      }),
      success: '地址已添加',
    );
    if (success && mounted) {
      setState(() {
        addressId = entry.id;
        address = entry.fullAddress;
      });
    }
  }

  Future<void> chooseAddress() async {
    final entries = availableAddresses;
    if (entries.isEmpty) {
      await addAddress();
      return;
    }
    final selectedIndex = await showRestaurantAddressSheet(
      context,
      title: '选择本次用餐分店',
      addresses: entries.map((entry) => entry.fullAddress).toList(),
      selectedIndex: entries.indexWhere((entry) => entry.id == addressId),
    );
    if (selectedIndex == null || !mounted) return;
    final selected = entries[selectedIndex];
    setState(() {
      addressId = selected.id;
      address = selected.fullAddress;
    });
  }

  void recalculate() {
    if (autoCost) total.text = money(bill.total);
  }

  void changeAutoCost(bool selected) {
    setState(() {
      autoCost = selected;
      recalculate();
    });
  }

  Future<void> save() async {
    if (_independentFoods && !dirty) {
      dismissDishUndo?.call();
      setState(() => leaving = true);
      Navigator.pop(context);
      return;
    }

    if (address.isEmpty) {
      showToast(context, '请选择或添加本次用餐地址');
      return;
    }
    final value = total.text.trim().isEmpty
        ? 0.0
        : double.tryParse(total.text.trim());
    if (value == null || !value.isFinite || value < 0) {
      showToast(context, '请输入有效的消费总额');
      return;
    }
    if (people.toSet().length != people.length) {
      showToast(context, '饭搭子姓名重复，请检查');
      return;
    }
    if (widget.draftOnly) {
      dismissDishUndo?.call();
      final result = Visit(
        id: widget.visit?.id ?? newId(),
        date: date,
        totalCost: value,
        currency: currency,
        companions: people,
        note: note.text.trim(),
        items: items,
        coupons: coupons,
        packages: packages,
        dishes: items.map((item) => item.name).toList(),
        autoCost: autoCost,
        isTakeaway: isTakeaway,
        addressId: addressId,
        address: address,
        imagePaths: images,
      );
      final draft = RestaurantVisitDraft(result, draftAddresses);
      if (widget.onSaveDraft case final saveDraft?) {
        setState(() => saving = true);
        final saved = await performAction(
          context,
          () => saveDraft(draft),
          success: '消费记录已保存',
        );
        if (!mounted) return;
        if (!saved) {
          setState(() => saving = false);
          return;
        }
      }
      setState(() => leaving = true);
      Navigator.pop(context, draft);
      return;
    }
    final store = MenuScope.of(context);
    dismissDishUndo?.call();
    setState(() => saving = true);
    final success = await performAction(context, () async {
      Future<String> keep(String path) async =>
          path.startsWith('${store.directory.path}/images/')
          ? path
          : await store.keepImage(path);
      final savedImages = await Future.wait(images.map(keep));
      final savedItems = _independentFoods
          ? items
          : await Future.wait(
              items.map(
                (i) async => VisitDish(
                  dishId: i.dishId,
                  isDish: i.isDish,
                  packageId: i.packageId,
                  name: i.name,
                  price: i.price,
                  quantity: i.quantity,
                  note: i.note,
                  imagePaths: await Future.wait(i.imagePaths.map(keep)),
                ),
              ),
            );
      await store.update(
        widget.visit == null
            ? MenuWriteScope.restaurant(widget.restaurant.id)
            : MenuWriteScope.visit(widget.restaurant.id, widget.visit!.id),
        (draft) {
          final r = draft.restaurants.firstWhere(
            (r) => r.id == widget.restaurant.id,
          );
          final current = widget.visit == null
              ? null
              : r.records
                    .where((visit) => visit.id == widget.visit!.id)
                    .firstOrNull;
          if (widget.visit != null) {
            requireUnchangedRecord(
              _visitMetadata(_savedVisit!),
              current == null ? null : _visitMetadata(current),
            );
          }
          final actualItems = _independentFoods ? current!.items : savedItems;
          final actualPackages = _independentFoods
              ? current!.packages
              : packages;
          if (addressId.isNotEmpty &&
              !r.addressEntries.any((a) => a.id == addressId)) {
            throw StateError('餐厅地址已变化，请重新选择分店');
          }
          final edited = Visit(
            id: widget.visit?.id ?? newId(),
            date: date,
            totalCost: autoCost
                ? VisitBill(
                    visitSubtotal(actualItems, actualPackages),
                    coupons,
                  ).total
                : value,
            currency: currency,
            companions: people,
            note: note.text.trim(),
            dishes: actualItems.map((i) => i.name).toList(),
            items: actualItems,
            coupons: coupons,
            packages: actualPackages,
            autoCost: autoCost,
            isTakeaway: isTakeaway,
            addressId: addressId,
            address: address,
            imagePaths: savedImages,
          );
          if (widget.visit == null) {
            r.records.add(edited);
          } else {
            r.records[r.records.indexWhere((v) => v.id == widget.visit!.id)] =
                edited;
          }
        },
      );
    });
    if (!mounted) return;
    if (success) {
      showToast(context, '消费记录已保存');
      setState(() => leaving = true);
      Navigator.pop(context);
    } else {
      setState(() => saving = false);
    }
  }

  void updateForm(VoidCallback update) => setState(update);

  @override
  Widget build(BuildContext context) => _buildEditor(context);
}
