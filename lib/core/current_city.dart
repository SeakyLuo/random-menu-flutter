import 'dart:io';
import 'package:geolocator/geolocator.dart';
import 'photo_location.dart';
import 'models.dart';

class CurrentCity {
  static const _lifetime = Duration(minutes: 5);
  static RestaurantAddress? _address;
  static DateTime? _updated;
  static Future<RestaurantAddress?>? _pending;

  static String? get cached => _cachedAddress?.city;
  static RestaurantAddress? get _cachedAddress =>
      _updated != null && DateTime.now().difference(_updated!) < _lifetime
      ? _address
      : null;

  static Future<String?> resolve() async {
    final city = cached;
    if (city != null) return city;
    if (!await _canLocate()) return null;
    return (await _currentRegion())?.city;
  }

  static Future<RestaurantAddress?> _currentRegion() {
    return _pending ??= _locate().whenComplete(() => _pending = null);
  }

  static Future<bool> _canLocate() async {
    final permission = await Geolocator.checkPermission();
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      return false;
    }
    return Geolocator.isLocationServiceEnabled();
  }

  static Future<RestaurantAddress?> regionForPicker() async {
    final cached = _cachedAddress;
    if (cached != null && cached.county.isNotEmpty) return cached;
    if (!await _canLocate()) return null;
    final last = await Geolocator.getLastKnownPosition();
    if (last != null &&
        DateTime.now().difference(last.timestamp) < _lifetime &&
        last.accuracy <= 1000) {
      final address = await resolveAddressAt(last.latitude, last.longitude);
      if (address != null &&
          address.county.isNotEmpty &&
          address.province.isNotEmpty) {
        return address;
      }
    }
    return _currentRegion();
  }

  static Future<RestaurantAddress?> _locate() async {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: Platform.isAndroid
          ? AndroidSettings(
              forceLocationManager: true,
              accuracy: LocationAccuracy.low,
              timeLimit: const Duration(seconds: 10),
            )
          : const LocationSettings(
              accuracy: LocationAccuracy.low,
              timeLimit: Duration(seconds: 10),
            ),
    );
    final address = await resolveAddressAt(
      position.latitude,
      position.longitude,
    );
    if (address == null || address.city.isEmpty) return null;
    _address = address;
    _updated = DateTime.now();
    return address;
  }
}
