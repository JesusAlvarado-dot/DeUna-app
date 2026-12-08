import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/data/providers.dart';
import '../../../core/format/formatters.dart';
import '../../../core/models/models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/deuna_api.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/business_cover.dart';
import '../../../core/widgets/common.dart';

/// Confirmación con el espacio congelado: cuenta regresiva, resumen y confirmar o soltar.
/// También muestra el estado de una reserva ya confirmada (al entrar por enlace).
class CheckoutScreen extends ConsumerWidget {
  const CheckoutScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final booking = ref.watch(bookingProvider(bookingId));
    return booking.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: ErrorView(error: e, onRetry: () => ref.invalidate(bookingProvider(bookingId))),
      ),
      data: (b) => _Checkout(initial: b),
    );
  }
}

class _Checkout extends ConsumerStatefulWidget {
  const _Checkout({required this.initial});

  final Booking initial;

  @override
  ConsumerState<_Checkout> createState() => _CheckoutState();
}

class _CheckoutState extends ConsumerState<_Checkout> {
  late Booking _booking = widget.initial;
  final _notes = TextEditingController();
  Timer? _timer;
  late Duration _clockOffset;
  Duration _remaining = Duration.zero;
  bool _busy = false;
  bool _expired = false;

  bool get _isHeld => _booking.status == BookingStatus.held && !_expired;

  @override
  void initState() {
    super.initState();
    // Contamos contra la hora del servidor, no la del teléfono.
    _clockOffset = _booking.serverTime.difference(DateTime.now().toUtc());
    if (_booking.status == BookingStatus.held) {
      _tick();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _notes.dispose();
    super.dispose();
  }

  void _tick() {
    final expires = _booking.holdExpiresAt;
    if (expires == null) return;
    final now = DateTime.now().toUtc().add(_clockOffset);
    final left = expires.difference(now);
    if (left <= Duration.zero) {
      _timer?.cancel();
      setState(() {
        _remaining = Duration.zero;
        _expired = true;
      });
      return;
    }
    setState(() => _remaining = left);
  }

  Future<void> _confirm() async {
    setState(() => _busy = true);
    try {
      final confirmed = await ref
          .read(deunaApiProvider)
          .confirm(_booking.id, _notes.text.trim().isEmpty ? null : _notes.text.trim());
      _timer?.cancel();
      ref.invalidate(myBookingsProvider);
      if (mounted) setState(() => _booking = confirmed);
    } catch (e) {
      if (!mounted) return;
      final error = ApiError.from(e);
      if (error.code == 'HOLD_EXPIRED' || error.code == 'INVALID_STATUS') {
        setState(() => _expired = true);
      }
      showSnack(context, error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmAttendance() async {
    setState(() => _busy = true);
    try {
      final updated = await ref.read(deunaApiProvider).confirmAttendance(_booking.id);
      ref.invalidate(myBookingsProvider);
      if (mounted) {
        setState(() => _booking = updated);
        showSnack(context, '¡Gracias! Le avisamos al negocio.');
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelBooking() async {
    final ok = await confirmDialog(
      context,
      title: '¿Cancelar la cita?',
      message: 'El espacio queda libre para otra persona.',
      confirmLabel: 'Cancelar cita',
      destructive: true,
    );
    if (!ok) return;
    setState(() => _busy = true);
    try {
      final updated = await ref.read(deunaApiProvider).cancel(_booking.id);
      ref.invalidate(myBookingsProvider);
      if (mounted) setState(() => _booking = updated);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _release() async {
    _timer?.cancel();
    try {
      await ref.read(deunaApiProvider).releaseHold(_booking.id);
    } catch (_) {
      // Si falla, la retención vence sola a los 10 minutos.
    }
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.business(_booking.businessId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _booking;
    return PopScope(
      canPop: !_isHeld,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_isHeld) return;
        final release = await confirmDialog(
          context,
          title: '¿Soltar el espacio?',
          message: 'Si salís, el horario queda libre para otra persona.',
          confirmLabel: 'Soltar y salir',
          destructive: true,
        );
        if (release && mounted) {
          await _release();
          if (mounted) _leave();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(switch (b.status) {
            BookingStatus.held when !_expired => 'Confirmá tu reserva',
            BookingStatus.held => 'Tiempo agotado',
            BookingStatus.pending => '¡Solicitud enviada!',
            _ => 'Tu reserva',
          }),
        ),
        body: ListView(
          padding: const EdgeInsets.only(bottom: DeunaSpace.xxl),
          children: [
            ContentWidth(
              maxWidth: 560,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: DeunaSpace.md),
                  if (b.status == BookingStatus.held && !_expired)
                    _Countdown(remaining: _remaining)
                  else if (b.status == BookingStatus.held)
                    const _Notice(
                      icon: Icons.timer_off_outlined,
                      title: 'Se acabó el tiempo',
                      message: 'El espacio quedó libre. Volvé y elegí un horario de nuevo.',
                    )
                  else if (b.status == BookingStatus.pending)
                    _Notice(
                      icon: Icons.check_circle_rounded,
                      title: '${b.businessName} ya tiene tu solicitud',
                      message: 'Te avisamos cuando la confirme. Podés verla en Reservas.',
                      positive: true,
                    )
                  else
                    _Notice(icon: Icons.event_note_rounded, title: b.status.label, message: null),
                  const SizedBox(height: DeunaSpace.lg),
                  _BookingSummary(booking: b),
                  if (_isHeld) ...[
                    const SizedBox(height: DeunaSpace.lg),
                    TextField(
                      controller: _notes,
                      maxLength: 500,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Nota para tu ${b.terms.staff} (opcional)',
                        hintText: b.terms.noteHint,
                      ),
                    ),
                    const SizedBox(height: DeunaSpace.sm),
                    const _PayAtShopNote(),
                    const SizedBox(height: DeunaSpace.lg),
                    FilledButton(
                      onPressed: _busy ? null : _confirm,
                      child: _busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Confirmar reserva'),
                    ),
                    const SizedBox(height: DeunaSpace.sm),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              await _release();
                              if (mounted) _leave();
                            },
                      child: const Text('Soltar el espacio'),
                    ),
                  ] else if (b.status == BookingStatus.held) ...[
                    const SizedBox(height: DeunaSpace.lg),
                    FilledButton(onPressed: _leave, child: const Text('Elegir otro horario')),
                  ] else ...[
                    const SizedBox(height: DeunaSpace.lg),
                    if (b.canConfirmAttendance) ...[
                      FilledButton.icon(
                        onPressed: _busy ? null : _confirmAttendance,
                        icon: const Icon(Icons.how_to_reg_rounded),
                        label: const Text('Sí voy'),
                      ),
                      const SizedBox(height: DeunaSpace.sm),
                    ],
                    if (b.attendanceConfirmed) ...[
                      Row(
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            color: Theme.of(context).colorScheme.secondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text('Le avisamos a ${b.businessName} que vas.')),
                        ],
                      ),
                      const SizedBox(height: DeunaSpace.md),
                    ],
                    OutlinedButton(
                      onPressed: () => context.go(AppRoutes.bookings),
                      child: const Text('Ver mis reservas'),
                    ),
                    if (b.canCancel) ...[
                      const SizedBox(height: DeunaSpace.sm),
                      TextButton(
                        onPressed: _busy ? null : _cancelBooking,
                        style: TextButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.error,
                        ),
                        child: const Text('No puedo ir: cancelar la cita'),
                      ),
                    ],
                    const SizedBox(height: DeunaSpace.sm),
                    OutlinedButton(
                      onPressed: () => context.go(AppRoutes.explore),
                      child: const Text('Volver al inicio'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({required this.remaining});

  final Duration remaining;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final minutes = remaining.inMinutes;
    final seconds = remaining.inSeconds % 60;
    final urgent = remaining.inSeconds <= 60;
    final total = const Duration(minutes: 10).inSeconds;
    final value = (remaining.inSeconds / total).clamp(0.0, 1.0);
    final color = urgent ? scheme.error : scheme.primary;
    return Container(
      padding: const EdgeInsets.all(DeunaSpace.lg),
      decoration: BoxDecoration(
        color: urgent ? scheme.errorContainer : scheme.primaryContainer,
        borderRadius: BorderRadius.circular(DeunaRadius.lg),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            height: 64,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: value,
                  strokeWidth: 6,
                  color: color,
                  backgroundColor: Colors.white.withValues(alpha: 0.6),
                ),
                Icon(Icons.lock_clock_rounded, color: color),
              ],
            ),
          ),
          const SizedBox(width: DeunaSpace.lg),
          Expanded(
            child: Semantics(
              liveRegion: true,
              label: 'Tu espacio está apartado. Quedan $minutes minutos y $seconds segundos.',
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tu espacio está apartado', style: text.titleMedium),
                  Text(
                    '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}',
                    style: text.displaySmall?.copyWith(
                      color: color,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text('Nadie más puede tomarlo mientras confirmás.', style: text.bodySmall),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.title, this.message, this.positive = false});

  final IconData icon;
  final String title;
  final String? message;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(DeunaSpace.lg),
      decoration: BoxDecoration(
        color: positive ? scheme.secondaryContainer : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(DeunaRadius.lg),
      ),
      child: Row(
        children: [
          Icon(icon, size: 36, color: positive ? scheme.secondary : scheme.onSurfaceVariant),
          const SizedBox(width: DeunaSpace.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleMedium),
                if (message != null) Text(message!, style: text.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingSummary extends StatelessWidget {
  const _BookingSummary({required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final b = booking;
    Widget row(IconData icon, String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: scheme.onSurfaceVariant),
          const SizedBox(width: DeunaSpace.md),
          Text(label, style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
          const SizedBox(width: DeunaSpace.md),
          Expanded(
            child: Text(value, style: text.titleSmall, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 84,
            child: BusinessCover(
              name: b.businessName,
              accentHue: b.accentHue,
              compact: true,
              icon: b.terms.icon,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(DeunaSpace.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(b.businessName, style: text.titleLarge),
                Text(b.businessAddress, style: text.bodySmall),
                const SizedBox(height: DeunaSpace.sm),
                const Divider(),
                row(b.terms.icon, 'Servicio', b.serviceName),
                row(Icons.person_outline_rounded, CategoryTerms.cap(b.terms.staff), b.staffName),
                row(Icons.calendar_today_outlined, 'Día', formatRelativeDay(b.startsAt)),
                row(
                  Icons.schedule_rounded,
                  'Hora',
                  '${formatTime(b.startsAt)} – ${formatTime(b.endsAt)}',
                ),
                const Divider(),
                row(Icons.payments_outlined, 'Total', formatColones(b.priceCrc)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PayAtShopNote extends StatelessWidget {
  const _PayAtShopNote();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(Icons.info_outline_rounded, size: 18, color: scheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'No cobramos nada en la app: pagás directamente en el negocio.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}
