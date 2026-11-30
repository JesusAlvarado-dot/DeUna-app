import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../core/models/models.dart';
import '../../../core/network/deuna_api.dart';

final ownerBusinessProvider = FutureProvider.autoDispose<OwnerBusiness>(
  (ref) => ref.watch(deunaApiProvider).ownerBusiness(),
);

final ownerStatsProvider = FutureProvider.autoDispose<OwnerStats>(
  (ref) => ref.watch(deunaApiProvider).ownerStats(),
);

final ownerPendingProvider = FutureProvider.autoDispose<List<OwnerBooking>>(
  (ref) => ref.watch(deunaApiProvider).ownerPending(),
);

/// Agenda de un día (clave: fecha ISO en hora de Costa Rica).
final ownerDayProvider = FutureProvider.autoDispose.family<List<OwnerBooking>, String>(
  (ref, isoDay) => ref.watch(deunaApiProvider).ownerBookings(DateTime.parse(isoDay)),
);

/// Refresca todo lo que depende de las reservas tras aceptar, rechazar, completar o cancelar.
void refreshOwnerBookings(WidgetRef ref, DateTime? day) {
  ref.invalidate(ownerPendingProvider);
  ref.invalidate(ownerStatsProvider);
  ref.invalidate(ownerDayProvider(isoDate(day ?? todayInCostaRica())));
}
