import 'package:geolocator/geolocator.dart';

import '../../core/models.dart';
import '../../core/geo_point.dart';
import '../../core/photo_location.dart';
import '../photo_import/import_models.dart';
import 'restaurant_distance.dart';

class RestaurantQuickDraft {
  final addresses = <RestaurantAddress>[];
  final records = <Visit>[];
  bool missingDates = false;
}

RestaurantAddress? _photoGroupAddress(
  int index,
  List<ImportPhoto> photos,
  List<RestaurantAddress?> resolvedAddresses,
) {
  final address = resolvedAddresses[index];
  final date = photos[index].date;
  if (address == null || date == null) return address;

  // A lone GPS reading can drift while the other photos agree on the venue.
  const window = Duration(minutes: 30);
  const extendedWindow = Duration(minutes: 10);
  const extendedDriftMeters = 1000;
  final point = address.location!;
  final nearby = <String, List<({int index, RestaurantAddress address})>>{};
  final recent = <String, List<RestaurantAddress>>{};
  for (final (otherIndex, other) in photos.indexed) {
    if (otherIndex == index || other.date == null) continue;
    final elapsed = other.date!.difference(date);
    if (elapsed > window) break;
    if (elapsed < -window) continue;
    final candidate = resolvedAddresses[otherIndex];
    if (candidate == null) continue;
    if (candidate.fullAddress == address.fullAddress) return address;
    final location = candidate.location!;
    final distance = Geolocator.distanceBetween(
      point.latitude,
      point.longitude,
      location.latitude,
      location.longitude,
    );
    if (distance <= restaurantAddressDriftMeters) {
      (nearby[candidate.fullAddress] ??= []).add((
        index: otherIndex,
        address: candidate,
      ));
    }
    if (distance <= extendedDriftMeters &&
        elapsed >= -extendedWindow &&
        elapsed <= extendedWindow) {
      (recent[candidate.fullAddress] ??= []).add(candidate);
    }
  }
  final supported = {
    for (final entry in recent.entries)
      if (entry.value.length >= 3) entry.key: entry.value.first,
    for (final entry in nearby.entries)
      if (entry.value.length >= 2) entry.key: entry.value.first.address,
  };
  if (supported.isNotEmpty) {
    return supported.length == 1 ? supported.values.single : address;
  }
  if (nearby.length != 1) return address;
  final candidate = nearby.values.single.single;
  // Keep the earlier address when two single photos nominate each other.
  return candidate.index < index ? candidate.address : address;
}

Future<RestaurantQuickDraft> buildRestaurantFromPhotos(
  List<String> paths, {
  List<RestaurantAddress> existingAddresses = const [],
}) async {
  final photos = <ImportPhoto>[];
  for (var offset = 0; offset < paths.length; offset += 8) {
    photos.addAll(
      await Future.wait(paths.skip(offset).take(8).map(readImportPhoto)),
    );
  }
  final draft = RestaurantQuickDraft();
  final now = DateTime.now();
  photos.sort((a, b) => (a.date ?? now).compareTo(b.date ?? now));
  final coordinates = [
    for (final photo in photos)
      if (photo.latitude != null && photo.longitude != null)
        (photo.latitude!, photo.longitude!)
      else
        null,
  ];
  final points = coordinates.whereType<(double, double)>().toSet().toList();
  final locations = <(double, double), RestaurantAddress?>{};
  for (var offset = 0; offset < points.length; offset += 4) {
    final batch = points.skip(offset).take(4).toList();
    final resolved = await Future.wait(
      batch.map((point) => resolvePhotoAddress(point.$1, point.$2)),
    );
    for (var i = 0; i < batch.length; i++) {
      locations[batch[i]] = resolved[i];
    }
  }

  final addresses = <String, RestaurantAddress>{};
  final latestByAddress = <String, Visit>{};
  final resolvedAddresses = [for (final point in coordinates) locations[point]];
  for (final (index, photo) in photos.indexed) {
    final date = photo.date ?? now;
    if (photo.date == null) draft.missingDates = true;
    final resolved = _photoGroupAddress(index, photos, resolvedAddresses);
    final point = coordinates[index];
    final matched = matchRestaurantAddress(
      existingAddresses,
      fullAddress: resolved?.fullAddress,
      location:
          resolved?.location ??
          (point == null
              ? null
              : GeoPoint(latitude: point.$1, longitude: point.$2)),
    );
    final candidate = matched ?? resolved;
    final address = candidate == null
        ? null
        : addresses.putIfAbsent(candidate.fullAddress, () => candidate);
    final addressId = address?.id ?? '';
    final dish = VisitDish(dishId: newId(), name: '', imagePaths: [photo.path]);
    final previous = latestByAddress[addressId];
    if (previous != null &&
        ((date.year == previous.date.year &&
                date.month == previous.date.month &&
                date.day == previous.date.day) ||
            date.difference(previous.date) <= const Duration(hours: 3))) {
      previous.items.add(dish);
    } else {
      final visit = Visit(
        id: newId(),
        date: date,
        addressId: addressId,
        address: address?.fullAddress ?? '',
        autoCost: true,
        items: [dish],
      );
      draft.records.add(visit);
      latestByAddress[addressId] = visit;
    }
  }
  draft.addresses.addAll(addresses.values);
  return draft;
}
