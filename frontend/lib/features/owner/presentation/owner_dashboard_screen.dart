import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/format/formatters.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/common.dart';
import '../../auth/application/session_controller.dart';
import '../application/owner_providers.dart';
import 'owner_booking_tile.dart';

/// Inicio del panel: indicadores del negocio y solicitudes por responder.
class OwnerDashboardScreen extends ConsumerWidget {
  const OwnerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = ref.watch(ownerBusinessProvider);
    final stats = ref.watch(ownerStatsProvider);
    final pending = ref.watch(ownerPendingProvider);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(business.value?.name ?? 'Mi barbería'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Más opciones',
            onSelected: (v) async {
              if (v == 'cliente') context.go(AppRoutes.explore);
              if (v == 'salir') {
                await ref.read(sessionProvider.notifier).logout();
                if (context.mounted) context.go(AppRoutes.welcome);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'cliente', child: Text('Ver la app como cliente')),
              PopupMenuItem(value: 'salir', child: Text('Cerrar sesión')),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(ownerStatsProvider);
          ref.invalidate(ownerPendingProvider);
          ref.invalidate(ownerBusinessProvider);
        },
        child: ListView(
          padding: const EdgeInsets.only(bottom: DeunaSpace.xxl),
          children: [
            ContentWidth(
              maxWidth: Breakpoints.maxContent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: DeunaSpace.sm),
                  Text(capitalize(formatLongDate(todayInCostaRica())), style: text.bodyMedium),
                  const SizedBox(height: DeunaSpace.lg),
                  stats.when(
                    loading: () => const SizedBox(height: 200, child: LoadingView()),
                    error: (e, _) =>
                        ErrorView(error: e, onRetry: () => ref.invalidate(ownerStatsProvider)),
                    data: (s) => _StatsGrid(stats: s),
                  ),
                  const SizedBox(height: DeunaSpace.xxl),
                  SectionHeader(
                    'Solicitudes por responder',
                    trailing: TextButton(
                      onPressed: () => context.go(AppRoutes.panelAgenda),
                      child: const Text('Ver agenda'),
                    ),
                  ),
                  pending.when(
                    loading: () => const LoadingView(),
                    error: (e, _) =>
                        ErrorView(error: e, onRetry: () => ref.invalidate(ownerPendingProvider)),
                    data: (list) => list.isEmpty
                        ? Card(
                            child: Padding(
                              padding: const EdgeInsets.all(DeunaSpace.xl),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.inbox_outlined,
                                    color: Theme.of(context).colorScheme.secondary,
                                  ),
                                  const SizedBox(width: DeunaSpace.md),
                                  const Expanded(
                                    child: Text('Estás al día: no hay solicitudes pendientes.'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : Column(
                            children: [
                              for (final b in list)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: DeunaSpace.md),
                                  child: OwnerBookingTile(booking: b, showDate: true),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats});

  final OwnerStats stats;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final percent = (s.commissionBasisPoints / 100).toStringAsFixed(
      s.commissionBasisPoints % 100 == 0 ? 0 : 1,
    );
    final tiles = [
      _Stat(Icons.today_rounded, 'Citas hoy', '${s.todayBookings}'),
      _Stat(
        Icons.mark_email_unread_outlined,
        'Por confirmar',
        '${s.pendingRequests}',
        highlight: s.pendingRequests > 0,
      ),
      _Stat(Icons.date_range_rounded, 'Próximos 7 días', '${s.next7DaysBookings}'),
      _Stat(
        Icons.payments_outlined,
        'Ingresos del mes',
        formatColones(s.monthRevenueCrc),
        footnote: '${s.monthCompleted} citas completadas',
      ),
      _Stat(
        Icons.percent_rounded,
        'Comisión DEUNA ($percent %)',
        formatColones(s.monthCommissionCrc),
        footnote: s.monthSubsidized > 0
            ? 'La promoción cubrió ${s.monthSubsidized} citas (${formatColones(s.monthSubsidyCrc)})'
            : 'Registrada · sin cobros automáticos',
      ),
      _Stat(
        Icons.person_off_outlined,
        'Ausencias del mes',
        '${s.monthNoShows}',
        footnote: 'Los recordatorios ayudan a bajarlas',
      ),
      _Stat(
        Icons.star_rounded,
        'Calificación',
        formatRating(s.ratingAverage),
        footnote: '${s.ratingCount} reseñas verificadas',
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900 ? 3 : 2;
        const gap = DeunaSpace.md;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [for (final t in tiles) SizedBox(width: width, child: t)],
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.label, this.value, {this.footnote, this.highlight = false});

  final IconData icon;
  final String label;
  final String value;
  final String? footnote;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: highlight ? scheme.primaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.all(DeunaSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: highlight ? scheme.primary : scheme.onSurfaceVariant),
            const SizedBox(height: DeunaSpace.md),
            Text(value, style: text.headlineMedium),
            Text(label, style: text.bodyMedium, maxLines: 2),
            if (footnote != null) ...[
              const SizedBox(height: 4),
              Text(footnote!, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ],
        ),
      ),
    );
  }
}
