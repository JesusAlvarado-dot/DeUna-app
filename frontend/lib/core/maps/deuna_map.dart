import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../theme/tokens.dart';

/// Punto que se dibuja en el mapa.
class MapPin {
  const MapPin({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.label,
    this.selected = false,
    this.icon = Icons.content_cut_rounded,
  });

  final String id;
  final double latitude;
  final double longitude;
  final String label;
  final bool selected;

  /// Ícono de la categoría del negocio (tijeras, mano…).
  final IconData icon;
}

/// Capa de abstracción del mapa.
///
/// Hoy usa OpenStreetMap (flutter_map, sin llave de API). El resto de la app solo conoce este
/// widget: cambiar a Google Maps es reimplementar este archivo, no tocar las pantallas.
class DeunaMap extends StatelessWidget {
  const DeunaMap({
    super.key,
    required this.centerLatitude,
    required this.centerLongitude,
    this.zoom = 13,
    this.pins = const [],
    this.userLatitude,
    this.userLongitude,
    this.onPinTap,
    this.interactive = true,
    this.controller,
  });

  final double centerLatitude;
  final double centerLongitude;
  final double zoom;
  final List<MapPin> pins;
  final double? userLatitude;
  final double? userLongitude;
  final void Function(MapPin pin)? onPinTap;
  final bool interactive;
  final MapController? controller;

  /// Uso de teselas de OSM: identificamos la app como pide su política de uso.
  static const _userAgent = 'cr.deuna.deuna';

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: LatLng(centerLatitude, centerLongitude),
        initialZoom: zoom,
        minZoom: 5,
        maxZoom: 18,
        interactionOptions: InteractionOptions(
          flags: interactive ? InteractiveFlag.all & ~InteractiveFlag.rotate : InteractiveFlag.none,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: _userAgent,
        ),
        MarkerLayer(
          markers: [
            if (userLatitude != null && userLongitude != null)
              Marker(
                point: LatLng(userLatitude!, userLongitude!),
                width: 22,
                height: 22,
                child: const _UserDot(),
              ),
            for (final pin in pins)
              Marker(
                point: LatLng(pin.latitude, pin.longitude),
                width: 44,
                height: 52,
                alignment: Alignment.topCenter,
                child: _Pin(pin: pin, onTap: onPinTap == null ? null : () => onPinTap!(pin)),
              ),
          ],
        ),
        const RichAttributionWidget(
          alignment: AttributionAlignment.bottomLeft,
          attributions: [TextSourceAttribution('© colaboradores de OpenStreetMap')],
        ),
      ],
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.pin, this.onTap});

  final MapPin pin;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = pin.selected ? DeunaColors.ink : DeunaColors.coral;
    return Semantics(
      button: onTap != null,
      label: pin.label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedScale(
          scale: pin.selected ? 1.15 : 1,
          duration: DeunaMotion.fast,
          alignment: Alignment.bottomCenter,
          child: Column(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [
                    BoxShadow(blurRadius: 8, color: Colors.black26, offset: Offset(0, 2)),
                  ],
                ),
                child: Icon(pin.icon, color: Colors.white, size: 18),
              ),
              Container(width: 3, height: 10, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

class _UserDot extends StatelessWidget {
  const _UserDot();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Tu ubicación',
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF2563EB),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black26)],
        ),
      ),
    );
  }
}
