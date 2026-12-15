import 'package:flutter/material.dart';
import '../../core/menu_store.dart';
import '../../core/models.dart';
import '../../ui/library_widgets.dart';
import 'restaurant_visit_editor.dart';
import 'restaurant_record_draft.dart';

Future<void> editRestaurantVisit(
  BuildContext context,
  Restaurant restaurant, {
  Visit? visit,
}) => pushMenuEditor<void>(
  context,
  RestaurantVisitEditor(restaurant: restaurant, visit: visit),
);

Future<void> editImportedRestaurantVisit(
  BuildContext context,
  Restaurant restaurant,
  Visit visit,
  List<RestaurantAddress> importedAddresses,
  ValueChanged<List<String>> onPhotosSelected,
) async {
  final store = MenuScope.of(context);
  final originalIds = restaurant.addressEntries.map((a) => a.id).toSet();
  final addresses = [...restaurant.addressEntries];
  final byText = {
    for (final address in addresses) address.fullAddress: address,
  };
  for (final imported in importedAddresses) {
    final address = byText.putIfAbsent(imported.fullAddress, () {
      addresses.add(imported);
      return imported;
    });
    if (visit.addressId == imported.id) {
      visit.addressId = address.id;
      visit.address = address.fullAddress;
    }
  }
  if (visit.addressId.isEmpty && addresses.length == 1) {
    visit.addressId = addresses.single.id;
    visit.address = addresses.single.fullAddress;
  }
  await pushMenuEditor<RestaurantVisitDraft>(
    context,
    RestaurantVisitEditor(
      restaurant: Restaurant(
        id: restaurant.id,
        name: restaurant.name,
        addressEntries: addresses,
      ),
      visit: visit,
      draftOnly: true,
      onPhotosSelected: onPhotosSelected,
      onSaveDraft: (draft) async {
        final changes = RestaurantRecordDraft([])..records.add(draft.visit);
        final prepared = (await changes.prepare(store)).single;
        if (prepared.autoCost) prepared.totalCost = prepared.bill.total;
        await store.update(MenuWriteScope.restaurant(restaurant.id), (data) {
          final current = data.restaurants.firstWhere(
            (r) => r.id == restaurant.id,
          );
          final byId = {
            for (final address in current.addressEntries) address.id: address,
          };
          final byText = {
            for (final address in current.addressEntries)
              address.fullAddress: address,
          };
          for (final address in draft.addresses) {
            if (originalIds.contains(address.id)) continue;
            final saved = byText.putIfAbsent(address.fullAddress, () {
              current.addressEntries.add(address);
              return address;
            });
            byId[address.id] = saved;
          }
          final address = byId[prepared.addressId];
          if (address == null) throw StateError('餐厅地址已变化，请重新选择分店');
          prepared.addressId = address.id;
          prepared.address = address.fullAddress;
          current.addresses = current.addressEntries
              .map((a) => a.fullAddress)
              .toList();
          current.records.add(prepared);
        });
      },
    ),
  );
}
