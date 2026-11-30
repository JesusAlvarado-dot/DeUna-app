import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/location/location_service.dart';
import '../../../core/models/models.dart';
import '../../../core/network/deuna_api.dart';

enum SortOption {
  distance('distance', 'Más cerca'),
  rating('rating', 'Mejor calificadas'),
  price('price', 'Más baratas');

  const SortOption(this.api, this.label);

  final String api;
  final String label;
}

class ExploreFilters {
  const ExploreFilters({
    this.query = '',
    this.sort = SortOption.distance,
    this.maxPrice,
    this.minRating,
    this.radiusKm = 25,
  });

  final String query;
  final SortOption sort;
  final int? maxPrice;
  final double? minRating;
  final int radiusKm;

  int get activeCount => (maxPrice != null ? 1 : 0) + (minRating != null ? 1 : 0);

  ExploreFilters copyWith({
    String? query,
    SortOption? sort,
    int? Function()? maxPrice,
    double? Function()? minRating,
    int? radiusKm,
  }) => ExploreFilters(
    query: query ?? this.query,
    sort: sort ?? this.sort,
    maxPrice: maxPrice != null ? maxPrice() : this.maxPrice,
    minRating: minRating != null ? minRating() : this.minRating,
    radiusKm: radiusKm ?? this.radiusKm,
  );
}

final exploreFiltersProvider = NotifierProvider<ExploreFiltersController, ExploreFilters>(
  ExploreFiltersController.new,
);

class ExploreFiltersController extends Notifier<ExploreFilters> {
  @override
  ExploreFilters build() => const ExploreFilters();

  void setQuery(String query) => state = state.copyWith(query: query);
  void setSort(SortOption sort) => state = state.copyWith(sort: sort);
  void setRadius(int km) => state = state.copyWith(radiusKm: km);
  void setFilters({int? maxPrice, double? minRating}) =>
      state = state.copyWith(maxPrice: () => maxPrice, minRating: () => minRating);
}

/// Barberías según la ubicación y los filtros actuales.
final exploreResultsProvider = FutureProvider.autoDispose<List<BusinessSummary>>((ref) async {
  final location = await ref.watch(userLocationProvider.future);
  final filters = ref.watch(exploreFiltersProvider);
  return ref
      .watch(deunaApiProvider)
      .searchBusinesses(
        lat: location.latitude,
        lng: location.longitude,
        radiusKm: filters.radiusKm,
        query: filters.query,
        category: 'barberia',
        sort: filters.sort.api,
        maxPrice: filters.maxPrice,
        minRating: filters.minRating,
      );
});
