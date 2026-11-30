import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/common.dart';
import '../application/owner_providers.dart';
import 'owner_booking_tile.dart';

/// Agenda diaria del negocio, con filtro por barbero.
class OwnerAgendaScreen extends ConsumerStatefulWidget {
  const OwnerAgendaScreen({super.key});

  @override
  ConsumerState<OwnerAgendaScreen> createState() => _OwnerAgendaScreenState();
}

class _OwnerAgendaScreenState extends ConsumerState<OwnerAgendaScreen> {
  DateTime _day = todayInCostaRica();
  String? _staffId;

  void _shift(int days) => setState(() => _day = _day.add(Duration(days: days)));

  @override
  Widget build(BuildContext context) {
    final bookings = ref.watch(ownerDayProvider(isoDate(_day)));
    final staff = ref.watch(ownerBusinessProvider).value?.staff ?? const <StaffItem>[];
    final text = Theme.of(context).textTheme;
    final isToday = _day == todayInCostaRica();

    return Scaffold(
      appBar: AppBar(title: const Text('Agenda')),
      body: Column(
        children: [
          ContentWidth(
            maxWidth: Breakpoints.maxContent,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Día anterior',
                  onPressed: () => _shift(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        isToday ? 'Hoy' : capitalize(weekdayName(_day.weekday)),
                        style: text.titleLarge,
                      ),
                      Text(
                        formatLongDate(_day).split(' ').skip(1).join(' '),
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Día siguiente',
                  onPressed: () => _shift(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
                if (!isToday)
                  TextButton(
                    onPressed: () => setState(() => _day = todayInCostaRica()),
                    child: const Text('Hoy'),
                  ),
              ],
            ),
          ),
          if (staff.length > 1)
            SizedBox(
              height: 48,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: DeunaSpace.gutter),
                scrollDirection: Axis.horizontal,
                children: [
                  ChoiceChip(
                    label: const Text('Todos'),
                    selected: _staffId == null,
                    onSelected: (_) => setState(() => _staffId = null),
                  ),
                  for (final s in staff) ...[
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(s.displayName),
                      selected: _staffId == s.id,
                      onSelected: (_) => setState(() => _staffId = s.id),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: DeunaSpace.sm),
          Expanded(
            child: bookings.when(
              skipLoadingOnRefresh: true,
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(
                error: e,
                onRetry: () => ref.invalidate(ownerDayProvider(isoDate(_day))),
              ),
              data: (all) {
                final list = all.where((b) => _staffId == null || b.staffId == _staffId).toList();
                if (list.isEmpty) {
                  return const MessageView(
                    icon: Icons.event_busy_outlined,
                    title: 'Sin citas este día',
                    message: 'Las reservas nuevas aparecen aquí apenas el cliente confirma.',
                  );
                }
                final live = list.where(
                  (b) => b.status != BookingStatus.cancelled && b.status != BookingStatus.rejected,
                );
                final total = live.fold<int>(0, (sum, b) => sum + b.priceCrc);
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(ownerDayProvider(isoDate(_day))),
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: DeunaSpace.xxl),
                    children: [
                      ContentWidth(
                        maxWidth: Breakpoints.maxContent,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: DeunaSpace.md),
                          child: Text(
                            '${live.length} citas · ${formatColones(total)} estimados',
                            style: text.titleSmall,
                          ),
                        ),
                      ),
                      for (final b in list)
                        ContentWidth(
                          maxWidth: Breakpoints.maxContent,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: DeunaSpace.md),
                            child: OwnerBookingTile(booking: b),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
