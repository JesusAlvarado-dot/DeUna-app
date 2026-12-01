import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/application/session_controller.dart';
import '../models/models.dart';
import '../network/deuna_api.dart';

/// Proveedores de datos compartidos entre pantallas.

final appInfoProvider = FutureProvider<AppInfo>((ref) => ref.watch(deunaApiProvider).appInfo());

final categoriesProvider = FutureProvider<List<Category>>(
  (ref) => ref.watch(deunaApiProvider).categories(),
);

final businessDetailProvider = FutureProvider.autoDispose.family<BusinessDetail, String>(
  (ref, id) => ref.watch(deunaApiProvider).business(id),
);

final businessReviewsProvider = FutureProvider.autoDispose.family<ReviewPage, String>(
  (ref, id) => ref.watch(deunaApiProvider).reviews(id),
);

final myBookingsProvider = FutureProvider.autoDispose<List<Booking>>((ref) {
  if (ref.watch(currentUserProvider) == null) return const [];
  return ref.watch(deunaApiProvider).myBookings();
});

final myWaitlistProvider = FutureProvider.autoDispose<List<WaitlistEntry>>((ref) {
  if (ref.watch(currentUserProvider) == null) return const [];
  return ref.watch(deunaApiProvider).myWaitlist();
});

final bookingProvider = FutureProvider.autoDispose.family<Booking, String>(
  (ref, id) => ref.watch(deunaApiProvider).booking(id),
);

/// Ids de favoritos del usuario (vacío sin sesión).
final favoriteIdsProvider = NotifierProvider<FavoriteIdsController, Set<String>>(
  FavoriteIdsController.new,
);

class FavoriteIdsController extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const {};
    Future.microtask(_load);
    return const {};
  }

  Future<void> _load() async {
    try {
      final ids = await ref.read(deunaApiProvider).favoriteIds();
      if (ref.mounted) state = ids.toSet();
    } catch (_) {
      // Sin favoritos no es bloqueante.
    }
  }

  /// Cambia el favorito de forma optimista; si la API falla, revierte y relanza el error.
  Future<void> toggle(String businessId) async {
    final wasFavorite = state.contains(businessId);
    state = wasFavorite ? ({...state}..remove(businessId)) : {...state, businessId};
    try {
      await ref.read(deunaApiProvider).setFavorite(businessId, !wasFavorite);
    } catch (e) {
      state = wasFavorite ? {...state, businessId} : ({...state}..remove(businessId));
      rethrow;
    }
  }
}
