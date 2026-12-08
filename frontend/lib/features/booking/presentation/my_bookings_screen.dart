import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/data/providers.dart';
import '../../../core/format/formatters.dart';
import '../../../core/models/models.dart';
import '../../../core/network/deuna_api.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/business_cover.dart';
import '../../../core/widgets/common.dart';

/// Historial de reservas: próximas e historial, con cancelar y reseñar.
class MyBookingsScreen extends ConsumerWidget {
  const MyBookingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = ref.watch(myBookingsProvider);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mis reservas'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Próximas'),
              Tab(text: 'Historial'),
            ],
          ),
        ),
        body: bookings.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(myBookingsProvider)),
          data: (all) {
            final upcoming = all.where((b) => b.status.isUpcoming).toList()
              ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
            final past = all.where((b) => !b.status.isUpcoming).toList();
            return TabBarView(
              children: [
                _BookingList(
                  items: upcoming,
                  header: const _WaitlistSection(),
                  empty: MessageView(
                    icon: Icons.event_available_rounded,
                    title: 'No tenés citas próximas',
                    message: 'Buscá una barbería o un salón de uñas y reservá en segundos.',
                    action: FilledButton(
                      onPressed: () => context.go(AppRoutes.explore),
                      child: const Text('Explorar'),
                    ),
                  ),
                ),
                _BookingList(
                  items: past,
                  empty: const MessageView(
                    icon: Icons.history_rounded,
                    title: 'Todavía no hay historial',
                    message: 'Aquí vas a ver tus citas completadas y podrás reseñarlas.',
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BookingList extends ConsumerWidget {
  const _BookingList({required this.items, required this.empty, this.header});

  final List<Booking> items;
  final Widget empty;
  final Widget? header;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waiting = header != null && (ref.watch(myWaitlistProvider).value ?? const []).isNotEmpty;
    if (items.isEmpty && !waiting) return empty;
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(myBookingsProvider);
        ref.invalidate(myWaitlistProvider);
      },
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: DeunaSpace.lg),
        children: [
          if (header != null) ContentWidth(child: header!),
          for (final b in items)
            Padding(
              padding: const EdgeInsets.only(bottom: DeunaSpace.md),
              child: ContentWidth(child: _BookingCard(booking: b)),
            ),
        ],
      ),
    );
  }
}

class _BookingCard extends ConsumerWidget {
  const _BookingCard({required this.booking});

  final Booking booking;

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final ok = await confirmDialog(
      context,
      title: '¿Cancelar la cita?',
      message: 'Se libera el espacio y el negocio verá la cancelación.',
      confirmLabel: 'Cancelar cita',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(deunaApiProvider).cancel(booking.id);
      ref.invalidate(myBookingsProvider);
      if (context.mounted) showSnack(context, 'Cita cancelada.');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final b = booking;
    return Card(
      child: InkWell(
        onTap: () => context.push(AppRoutes.business(b.businessId)),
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
                      width: 52,
                      height: 52,
                      child: BusinessCover(
                        name: b.businessName,
                        accentHue: b.accentHue,
                        compact: true,
                        icon: b.terms.icon,
                      ),
                    ),
                  ),
                  const SizedBox(width: DeunaSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.businessName, style: text.titleMedium),
                        Text('${b.serviceName} · ${b.staffName}', style: text.bodySmall),
                      ],
                    ),
                  ),
                  StatusPill(b.status),
                ],
              ),
              const SizedBox(height: DeunaSpace.md),
              Row(
                children: [
                  Icon(Icons.schedule_rounded, size: 18, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${formatRelativeDay(b.startsAt)}, ${formatTime(b.startsAt)}',
                      style: text.titleSmall,
                    ),
                  ),
                  Text(formatColones(b.priceCrc), style: text.titleSmall),
                ],
              ),
              if (b.status == BookingStatus.pending) ...[
                const SizedBox(height: DeunaSpace.sm),
                Text(
                  'Esperando que ${b.businessName} confirme.',
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
              if (b.status == BookingStatus.held || b.canCancel || b.canReview || b.reviewed) ...[
                const SizedBox(height: DeunaSpace.md),
                Wrap(
                  spacing: 8,
                  children: [
                    if (b.status == BookingStatus.held)
                      FilledButton.tonal(
                        onPressed: () => context.push(AppRoutes.booking(b.id)),
                        child: const Text('Terminar de confirmar'),
                      ),
                    if (b.canReview)
                      FilledButton.icon(
                        onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => ReviewSheet(booking: b),
                        ),
                        icon: const Icon(Icons.star_rounded),
                        label: const Text('Reseñar'),
                      ),
                    if (b.reviewed)
                      Chip(
                        avatar: Icon(Icons.check_rounded, size: 16, color: scheme.secondary),
                        label: const Text('Reseñada'),
                      ),
                    if (b.canCancel)
                      OutlinedButton(
                        onPressed: () => _cancel(context, ref),
                        child: const Text('Cancelar'),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Hoja para reseñar una cita completada (reseña verificada).
class ReviewSheet extends ConsumerStatefulWidget {
  const ReviewSheet({super.key, required this.booking});

  final Booking booking;

  @override
  ConsumerState<ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends ConsumerState<ReviewSheet> {
  int _rating = 0;
  final _comment = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(deunaApiProvider)
          .review(
            widget.booking.id,
            _rating,
            _comment.text.trim().isEmpty ? null : _comment.text.trim(),
          );
      ref.invalidate(myBookingsProvider);
      ref.invalidate(businessDetailProvider(widget.booking.businessId));
      ref.invalidate(businessReviewsProvider(widget.booking.businessId));
      if (mounted) {
        Navigator.pop(context);
        showSnack(context, '¡Gracias! Tu reseña ya está publicada.');
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const labels = ['', 'Mala', 'Regular', 'Buena', 'Muy buena', '¡Excelente!'];
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('¿Cómo te fue?', style: text.headlineSmall),
          Text(
            '${widget.booking.serviceName} con ${widget.booking.staffName} en ${widget.booking.businessName}',
            style: text.bodyMedium,
          ),
          const SizedBox(height: DeunaSpace.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  iconSize: 40,
                  tooltip: '$i ${i == 1 ? 'estrella' : 'estrellas'}',
                  onPressed: () => setState(() => _rating = i),
                  icon: Icon(
                    i <= _rating ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: i <= _rating ? DeunaColors.star : Theme.of(context).colorScheme.outline,
                  ),
                ),
            ],
          ),
          Center(child: Text(labels[_rating], style: text.titleSmall)),
          const SizedBox(height: DeunaSpace.md),
          TextField(
            controller: _comment,
            maxLines: 3,
            maxLength: 1000,
            decoration: const InputDecoration(labelText: 'Contanos más (opcional)'),
          ),
          const SizedBox(height: DeunaSpace.sm),
          FilledButton(
            onPressed: _rating == 0 || _busy ? null : _submit,
            child: const Text('Publicar reseña'),
          ),
        ],
      ),
    );
  }
}

/// Listas de espera activas del cliente (arriba de las próximas citas).
class _WaitlistSection extends ConsumerWidget {
  const _WaitlistSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(myWaitlistProvider).value ?? const <WaitlistEntry>[];
    if (entries.isEmpty) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: DeunaSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('En lista de espera', style: text.titleMedium),
          const SizedBox(height: DeunaSpace.sm),
          for (final e in entries)
            Card(
              color: e.notified ? scheme.secondaryContainer : null,
              child: ListTile(
                leading: Icon(
                  e.notified ? Icons.bolt_rounded : Icons.hourglass_top_rounded,
                  color: e.notified ? scheme.secondary : scheme.onSurfaceVariant,
                ),
                title: Text('${e.businessName} · ${e.serviceName}'),
                subtitle: Text(
                  e.notified
                      ? '¡Se liberó un espacio! Apartalo antes que otra persona.'
                      : '${capitalize(formatLongDate(e.day))}, '
                            '${formatMinuteOfDay(e.fromMinute)} – ${formatMinuteOfDay(e.toMinute % 1440 == 0 && e.toMinute > 0 ? 1439 : e.toMinute)}'
                            '${e.staffName != null ? ' · con ${e.staffName}' : ''}',
                ),
                onTap: () => context.push(AppRoutes.book(e.businessId)),
                trailing: IconButton(
                  tooltip: 'Salir de la lista',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () async {
                    try {
                      await ref.read(deunaApiProvider).leaveWaitlist(e.id);
                      ref.invalidate(myWaitlistProvider);
                    } catch (error) {
                      if (context.mounted) showError(context, error);
                    }
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}
