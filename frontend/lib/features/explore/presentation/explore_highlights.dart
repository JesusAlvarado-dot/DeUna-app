import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/format/formatters.dart';
import '../../../core/models/models.dart';
import '../../../core/network/deuna_api.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/business_cover.dart';
import '../../auth/application/session_controller.dart';
import '../../booking/application/hold_action.dart';
import '../application/explore_controller.dart';

final rebookProvider = FutureProvider.autoDispose<RebookSuggestion?>((ref) async {
  if (ref.watch(currentUserProvider) == null) return null;
  try {
    return await ref.watch(deunaApiProvider).rebook();
  } catch (_) {
    return null;
  }
});

/// Tarjeta "De una": la puerta al primer espacio libre cerca, en la categoría que se explora.
class DeUnaCard extends ConsumerWidget {
  const DeUnaCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final terms = ref.watch(exploreFiltersProvider).terms;
    final text = Theme.of(context).textTheme;
    return Material(
      color: DeunaColors.ink,
      borderRadius: BorderRadius.circular(DeunaRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(AppRoutes.quick),
        child: Padding(
          padding: const EdgeInsets.all(DeunaSpace.lg),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: DeunaColors.coralBright,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 28),
              ),
              const SizedBox(width: DeunaSpace.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(terms.quickTitle, style: text.titleLarge?.copyWith(color: Colors.white)),
                    Text(
                      'El primer espacio libre cerca, de ${terms.allPlaces}.',
                      style: text.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.75)),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Repetir mi última cita": mismo negocio, servicio y profesional, en la fecha que toca.
class RebookCard extends ConsumerStatefulWidget {
  const RebookCard({super.key});

  @override
  ConsumerState<RebookCard> createState() => _RebookCardState();
}

class _RebookCardState extends ConsumerState<RebookCard> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final suggestion = ref.watch(rebookProvider).value;
    if (suggestion == null) return const SizedBox.shrink();
    final s = suggestion;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: DeunaSpace.md),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(DeunaSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(DeunaRadius.sm),
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: BusinessCover(
                        name: s.businessName,
                        accentHue: s.accentHue,
                        compact: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: DeunaSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Repetir tu última cita', style: text.titleMedium),
                        Text(
                          'Venís cada ${s.everyDays} días, más o menos.',
                          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: DeunaSpace.md),
              Text(
                '${s.serviceName} en ${s.businessName}'
                '${s.sameStaff && s.staffName != null ? ' con ${s.staffName}' : ''}',
                style: text.bodyMedium,
              ),
              Text(
                '${formatRelativeDay(s.startsAt)}, ${formatTime(s.startsAt)} · ${formatColones(s.priceCrc)}',
                style: text.titleSmall,
              ),
              const SizedBox(height: DeunaSpace.md),
              Row(
                children: [
                  FilledButton.icon(
                    onPressed: _busy
                        ? null
                        : () async {
                            setState(() => _busy = true);
                            await holdAndCheckout(
                              context,
                              ref,
                              businessId: s.businessId,
                              serviceId: s.serviceId,
                              staffId: s.staffId,
                              startsAt: s.startsAt,
                            );
                            if (mounted) {
                              setState(() => _busy = false);
                              ref.invalidate(rebookProvider);
                            }
                          },
                    icon: const Icon(Icons.replay_rounded),
                    label: const Text('Apartar'),
                  ),
                  const SizedBox(width: DeunaSpace.sm),
                  TextButton(
                    onPressed: () => context.push(
                      AppRoutes.book(s.businessId, serviceId: s.serviceId, staffId: s.staffId),
                    ),
                    child: const Text('Otro horario'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
