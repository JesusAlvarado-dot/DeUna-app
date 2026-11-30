import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

/// De dónde salió la ubicación que usamos para buscar.
enum LocationSource { gps, fallback }

class UserLocation {
  const UserLocation({
    required this.latitude,
    required this.longitude,
    required this.source,
    this.reason,
  });

  final double latitude;
  final double longitude;
  final LocationSource source;

  /// Por qué no se usó el GPS (para explicárselo al usuario).
  final String? reason;

  bool get isPrecise => source == LocationSource.gps;
}

/// Centro de San José: punto de partida cuando no hay permiso o el GPS falla.
/// Siempre se muestra como "ubicación aproximada", nunca como la ubicación real.
const sanJoseCenter = UserLocation(
  latitude: 9.9333,
  longitude: -84.0833,
  source: LocationSource.fallback,
);

class LocationService {
  Future<UserLocation> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return _fallback('La ubicación del dispositivo está apagada.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return _fallback('No diste permiso para usar tu ubicación.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return UserLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        source: LocationSource.gps,
      );
    } catch (_) {
      return _fallback('No pudimos obtener tu ubicación.');
    }
  }

  UserLocation _fallback(String reason) => UserLocation(
    latitude: sanJoseCenter.latitude,
    longitude: sanJoseCenter.longitude,
    source: LocationSource.fallback,
    reason: reason,
  );
}

final locationServiceProvider = Provider<LocationService>((ref) => LocationService());

/// Ubicación usada para buscar. Se pide una vez; `ref.invalidate` la vuelve a pedir.
final userLocationProvider = FutureProvider<UserLocation>(
  (ref) => ref.watch(locationServiceProvider).current(),
);
