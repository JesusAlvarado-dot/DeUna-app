import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/format/formatters.dart';
import '../../../core/location/location_service.dart';
import '../../../core/models/models.dart';
import '../../../core/network/deuna_api.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/business_cover.dart';
import '../../../core/widgets/common.dart';
import '../../booking/application/hold_action.dart';
import '../application/explore_controller.dart';

final _quickSlotsProvider = FutureProvider.autoDispose.family<List<QuickSlot>, ServiceKind>((
  ref,
  kind,
) async {
  final location = await ref.watch(userLocationProvider.future);
  return ref
      .watch(deunaApiProvider)
      .quickSlots(lat: location.latitude, lng: location.longitude, kind: kind);
});

/// "De una": el primer espacio libre cerca, de todos los negocios de la categoría a la vez.
class QuickSlotsScreen extends ConsumerStatefulWidget {
  const QuickSlotsScreen({super.key});

  @override
  ConsumerState<QuickSlotsScreen> createState() => _QuickSlotsScreenState();
}

class _QuickSlotsScreenState extends ConsumerState<QuickSlotsScreen> {
  /// Arranca en la categoría que se estaba explorando.
  late CategoryTerms _terms = ref.read(exploreFiltersProvider).terms.quickKinds.isEmpty
      ? CategoryTerms.barberia
      : ref.read(exploreFiltersProvider).terms;
  late ServiceKind _kind = _terms.quickKinds.first;
  String? _holding;

  void _setCategory(CategoryTerms terms) => setState(() {
    _terms = terms;
    _kind = terms.quickKinds.first;
  });

  @override
  Widget build(BuildContext context) {
    final slots = ref.watch(_quickSlotsProvider(_kind));
    final location = ref.watch(userLocationProvider).value;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('De una')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(_quickSlotsProvider(_kind)),
        child: ListView(
          padding: const EdgeInsets.only(bottom: DeunaSpace.xxl),
          children: [
            ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Lo más pronto, cerca de vos', style: text.headlineMedium),
                  const SizedBox(height: 4),
                  Text(
                    location == null || location.isPrecise
                        ? 'Espacios libres de hoy y mañana en ${_terms.places} a menos de 10 km.'
                        : 'Usando San José como referencia (sin tu ubicación).',
                    style: text.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: DeunaSpace.lg),
                  SegmentedButton<CategoryTerms>(
                    showSelectedIcon: false,
                    segments: [
                      for (final t in CategoryTerms.active)
                        ButtonSegment(
                          value: t,
                          icon: Icon(t.icon, size: 18),
                          label: Text(CategoryTerms.cap(t.places)),
                        ),
                    ],
                    selected: {_terms},
                    onSelectionChanged: (v) => _setCategory(v.first),
                  ),
                  const SizedBox(height: DeunaSpace.md),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final kind in _terms.quickKinds)
                        ChoiceChip(
                          label: Text(kind.label),
                          selected: _kind == kind,
                          onSelected: (_) => setState(() => _kind = kind),
                        ),
                    ],
                  ),
                  const SizedBox(height: DeunaSpace.lg),
                ],
              ),
            ),
            ...slots.when(
              loading: () => [
                const SizedBox(height: 240, child: LoadingView(message: 'Buscando espacios…')),
              ],
              error: (e, _) => [
                ErrorView(error: e, onRetry: () => ref.invalidate(_quickSlotsProvider(_kind))),
              ],
              data: (list) => list.isEmpty
                  ? [
                      MessageView(
                        icon: Icons.event_busy_rounded,
                        title: 'Nada libre por ahora',
                        message:
                            'No hay espacios de ${_kind.label.toLowerCase()} hoy ni mañana cerca. '
                            'Probá otro servicio o buscá por ${_terms.place}.',
                        action: OutlinedButton(
                          onPressed: () {
                            ref.read(exploreFiltersProvider.notifier).setCategory(_terms.slug);
                            context.go(AppRoutes.explore);
                          },
                          child: Text('Buscar ${_terms.places}'),
                        ),
                      ),
                    ]
                  : [
                      for (final slot in list)
                        ContentWidth(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: DeunaSpace.md),
                            child: _QuickSlotCard(
                              slot: slot,
                              busy: _holding == '${slot.businessId}${slot.startsAt}',
                              onHold: () async {
                                setState(() => _holding = '${slot.businessId}${slot.startsAt}');
                                await holdAndCheckout(
                                  context,
                                  ref,
                                  businessId: slot.businessId,
                                  serviceId: slot.serviceId,
                                  startsAt: slot.startsAt,
                                );
                                if (mounted) {
                                  setState(() => _holding = null);
                                  ref.invalidate(_quickSlotsProvider(_kind));
                                }
                              },
                            ),
                          ),
                        ),
                    ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickSlotCard extends StatelessWidget {
  const _QuickSlotCard({required this.slot, required this.busy, required this.onHold});

  final QuickSlot slot;
  final bool busy;
  final VoidCallback onHold;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        onTap: () => context.push(AppRoutes.business(slot.businessId)),
        child: Padding(
          padding: const EdgeInsets.all(DeunaSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 84,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(DeunaRadius.md),
                    ),
                    child: Column(
                      children: [
                        Text(
                          formatRelativeDay(slot.startsAt),
                          style: text.labelSmall?.copyWith(color: scheme.onPrimaryContainer),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          formatTime(slot.startsAt).replaceAll(' ', ' '),
                          style: text.titleSmall?.copyWith(color: scheme.onPrimaryContainer),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: DeunaSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child: BusinessCover(
                                  name: slot.businessName,
                                  accentHue: slot.accentHue,
                                  compact: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                slot.businessName,
                                style: text.titleSmall,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${slot.serviceName} · ${formatColones(slot.priceCrc)}',
                          style: text.bodyMedium,
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            RatingBadge(
                              average: slot.ratingAverage,
                              count: slot.ratingCount,
                              dense: true,
                            ),
                            if (slot.distanceKm != null)
                              Text(formatDistance(slot.distanceKm), style: text.bodySmall),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: DeunaSpace.md),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: busy ? null : onHold,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  child: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                        )
                      : const Text('Apartar'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
