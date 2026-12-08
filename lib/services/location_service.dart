import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

class LocationException implements Exception {
  final String message;
  LocationException(this.message);
  @override
  String toString() => message;
}

/// GPS access (requirements 4.2.2 and 4.2.4).
class LocationService {
  static Future<void> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw LocationException('Location (GPS) is turned off. Please turn it on.');
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied) {
      throw LocationException('Location permission was denied.');
    }
    if (perm == LocationPermission.deniedForever) {
      throw LocationException('Location permission is blocked. Enable it in your phone settings.');
    }
  }

  static Future<LatLng> current() async {
    await ensurePermission();
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
    );
    return LatLng(p.latitude, p.longitude);
  }

  /// Continuous updates while an emergency is active.
  static Stream<LatLng> track({int distanceFilterMeters = 5}) => Geolocator.getPositionStream(
        locationSettings: LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: distanceFilterMeters),
      ).map((p) => LatLng(p.latitude, p.longitude));

  static String mapsLink(LatLng p) => 'https://maps.google.com/?q=${p.latitude},${p.longitude}';

  /// Opens turn-by-turn directions to [p] in Google Maps (security officers).
  static Future<void> navigateTo(LatLng p) async {
    final uri = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${p.latitude},${p.longitude}&travelmode=walking');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
