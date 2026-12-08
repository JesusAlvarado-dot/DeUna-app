import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/location/location_service.dart';
import '../../../core/maps/deuna_map.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/common.dart';
import '../application/explore_controller.dart';
import 'business_card.dart';

/// Mapa de negocios cercanos de la categoría elegida (mismos filtros que Explorar).
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  final _controller = MapController();
  String? _selectedId;

  @override
  Widget build(BuildContext context) {
    final location = ref.watch(userLocationProvider);
    final results = ref.watch(exploreResultsProvider);

    return Scaffold(
      body: location.when(
        loading: () => const LoadingView(message: 'Buscando tu ubicación…'),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(userLocationProvider)),
        data: (loc) {
          final list = results.value ?? const <BusinessSummary>[];
          BusinessSummary? selected;
          for (final b in list) {
            if (b.id == _selectedId) selected = b;
          }
          return Stack(
            children: [
              Positioned.fill(
                child: DeunaMap(
                  controller: _controller,
                  centerLatitude: loc.latitude,
                  centerLongitude: loc.longitude,
                  zoom: 12.5,
                  userLatitude: loc.isPrecise ? loc.latitude : null,
                  userLongitude: loc.isPrecise ? loc.longitude : null,
                  pins: [
                    for (final b in list)
                      MapPin(
                        id: b.id,
                        latitude: b.latitude,
                        longitude: b.longitude,
                        label: b.name,
                        selected: b.id == _selectedId,
                        icon: b.terms.icon,
                      ),
                  ],
                  onPinTap: (pin) => setState(() => _selectedId = pin.id),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(DeunaSpace.gutter),
                  child: Row(
                    children: [
                      Expanded(
                        child: Material(
                          color: Theme.of(context).colorScheme.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(999),
                          elevation: 2,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            child: Text(
                              results.isLoading
                                  ? 'Buscando…'
                                  : '${list.length} ${ref.watch(exploreFiltersProvider).terms.places} · '
                                        '${loc.isPrecise ? 'cerca de vos' : 'San José (aprox.)'}',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'Centrar en mi ubicación',
                        onPressed: () => _controller.move(LatLng(loc.latitude, loc.longitude), 13),
                        icon: const Icon(Icons.my_location_rounded),
                      ),
                    ],
                  ),
                ),
              ),
              if (selected != null)
                Positioned(
                  left: DeunaSpace.gutter,
                  right: DeunaSpace.gutter,
                  bottom: DeunaSpace.gutter,
                  child: SafeArea(
                    top: false,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Stack(
                          children: [
                            BusinessCard(business: selected),
                            Positioned(
                              top: 8,
                              left: 8,
                              child: IconButton.filledTonal(
                                tooltip: 'Cerrar',
                                onPressed: () => setState(() => _selectedId = null),
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
