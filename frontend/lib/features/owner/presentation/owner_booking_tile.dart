import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../core/models/models.dart';
import '../../../core/network/deuna_api.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/business_cover.dart';
import '../../../core/widgets/common.dart';
import '../application/owner_providers.dart';

/// Una reserva vista por el negocio, con sus acciones según el estado.
class OwnerBookingTile extends ConsumerStatefulWidget {
  const OwnerBookingTile({super.key, required this.booking, this.showDate = false});

  final OwnerBooking booking;
  final bool showDate;

  @override
  ConsumerState<OwnerBookingTile> createState() => _OwnerBookingTileState();
}

class _OwnerBookingTileState extends ConsumerState<OwnerBookingTile> {
  bool _busy = false;

  Future<void> _act(String action, String done) async {
    if (action == 'reject' || action == 'cancel') {
      final ok = await confirmDialog(
        context,
        title: action == 'reject' ? '¿Rechazar la solicitud?' : '¿Cancelar la cita?',
        message: 'El cliente verá el cambio en su lista de reservas.',
        confirmLabel: action == 'reject' ? 'Rechazar' : 'Cancelar cita',
        destructive: true,
      );
      if (!ok) return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(deunaApiProvider).ownerAct(widget.booking.id, action);
      final cr = toCostaRica(widget.booking.startsAt);
      refreshOwnerBookings(ref, DateTime(cr.year, cr.month, cr.day));
      if (mounted) showSnack(context, done);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final started = !DateTime.now().toUtc().isBefore(b.startsAt);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(DeunaSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 74,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(formatTime(b.startsAt), style: text.titleMedium),
                      Text(formatDuration(b.durationMinutes), style: text.bodySmall),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          InitialsAvatar(
                            name: b.customerName,
                            radius: 14,
                            hue: b.customerName.hashCode % 360,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              b.customerName,
                              style: text.titleSmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('${b.serviceName} · ${b.staffName}', style: text.bodyMedium),
                      if (widget.showDate)
                        Text(formatRelativeDay(b.startsAt), style: text.bodySmall),
                      if (b.customerPhone != null)
                        Text(
                          b.customerPhone!,
                          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      if (b.attendanceConfirmed)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              Icon(Icons.how_to_reg_rounded, size: 16, color: scheme.secondary),
                              const SizedBox(width: 4),
                              Text(
                                'Confirmó que viene',
                                style: text.labelSmall?.copyWith(color: scheme.secondary),
                              ),
                            ],
                          ),
                        ),
                      if (b.customerNoShows > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              Icon(Icons.warning_amber_rounded, size: 16, color: scheme.tertiary),
                              const SizedBox(width: 4),
                              Text(
                                b.customerNoShows == 1
                                    ? 'No llegó a 1 cita anterior'
                                    : 'No llegó a ${b.customerNoShows} citas anteriores',
                                style: text.labelSmall?.copyWith(color: scheme.tertiary),
                              ),
                            ],
                          ),
                        ),
                      if (b.status == BookingStatus.completed && b.commissionCrc != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            b.subsidized
                                ? 'Comisión cubierta por la promoción'
                                : 'Comisión DEUNA: ${formatColones(b.commissionCrc!)}',
                            style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      if (b.notes != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainer,
                            borderRadius: BorderRadius.circular(DeunaRadius.sm),
                          ),
                          child: Text('“${b.notes}”', style: text.bodySmall),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    StatusPill(b.status),
                    const SizedBox(height: 6),
                    Text(formatColones(b.priceCrc), style: text.titleSmall),
                  ],
                ),
              ],
            ),
            if (b.status == BookingStatus.held)
              Padding(
                padding: const EdgeInsets.only(top: DeunaSpace.sm),
                child: Text(
                  'Un cliente está confirmando este espacio ahora.',
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            if (b.status == BookingStatus.pending || b.status == BookingStatus.confirmed) ...[
              const SizedBox(height: DeunaSpace.md),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  if (b.status == BookingStatus.pending) ...[
                    OutlinedButton(
                      onPressed: _busy ? null : () => _act('reject', 'Solicitud rechazada.'),
                      child: const Text('Rechazar'),
                    ),
                    FilledButton(
                      onPressed: _busy ? null : () => _act('accept', 'Cita confirmada.'),
                      child: const Text('Aceptar'),
                    ),
                  ],
                  if (b.status == BookingStatus.confirmed) ...[
                    if (started)
                      OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => _act('no_show', 'Registrado: el cliente no llegó.'),
                        child: const Text('No llegó'),
                      ),
                    if (!started)
                      OutlinedButton(
                        onPressed: _busy ? null : () => _act('cancel', 'Cita cancelada.'),
                        child: const Text('Cancelar'),
                      ),
                    FilledButton.tonal(
                      onPressed: _busy || !started
                          ? null
                          : () => _act('complete', 'Cita completada. El cliente ya puede reseñar.'),
                      child: Text(started ? 'Marcar completada' : 'Completar al iniciar'),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
