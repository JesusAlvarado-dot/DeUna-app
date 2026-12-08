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
import '../../auth/application/session_controller.dart';
import '../application/hold_action.dart';

typedef _AvailabilityKey = ({String businessId, String serviceId, String date, String? staffId});

final _availabilityProvider = FutureProvider.autoDispose.family<Availability, _AvailabilityKey>(
  (ref, key) => ref
      .watch(deunaApiProvider)
      .availability(
        businessId: key.businessId,
        serviceId: key.serviceId,
        date: DateTime.parse(key.date),
        staffId: key.staffId,
      ),
);

/// Reservar: servicio → profesional (o sin preferencia) → día → hora → apartar espacio.
class BookingFlowScreen extends ConsumerStatefulWidget {
  const BookingFlowScreen({
    super.key,
    required this.businessId,
    this.initialServiceId,
    this.initialStaffId,
  });

  final String businessId;
  final String? initialServiceId;
  final String? initialStaffId;

  @override
  ConsumerState<BookingFlowScreen> createState() => _BookingFlowScreenState();
}

class _BookingFlowScreenState extends ConsumerState<BookingFlowScreen> {
  String? _serviceId;
  String? _staffId;
  late DateTime _date = todayInCostaRica();
  Slot? _slot;
  bool _holding = false;
  bool _initialized = false;

  void _init(BusinessDetail b) {
    if (_initialized) return;
    _initialized = true;
    _serviceId = b.services.any((s) => s.id == widget.initialServiceId)
        ? widget.initialServiceId
        : (b.services.isEmpty ? null : b.services.first.id);
    _staffId = b.staff.any((s) => s.id == widget.initialStaffId) ? widget.initialStaffId : null;
    // Primer día abierto desde hoy.
    for (var i = 0; i < 14; i++) {
      final day = todayInCostaRica().add(Duration(days: i));
      if (b.hoursFor(day.weekday) != null) {
        _date = day;
        break;
      }
    }
  }

  _AvailabilityKey? get _key => _serviceId == null
      ? null
      : (
          businessId: widget.businessId,
          serviceId: _serviceId!,
          date: isoDate(_date),
          staffId: _staffId,
        );

  Future<void> _hold(BusinessDetail business) async {
    final slot = _slot;
    if (slot == null || _serviceId == null) return;
    setState(() => _holding = true);
    await holdAndCheckout(
      context,
      ref,
      businessId: business.id,
      serviceId: _serviceId!,
      staffId: _staffId,
      startsAt: slot.startsAt,
    );
    // Al volver (confirmó, soltó el espacio o venció) la disponibilidad pudo cambiar.
    if (!mounted) return;
    setState(() {
      _holding = false;
      _slot = null;
    });
    if (_key != null) ref.invalidate(_availabilityProvider(_key!));
  }

  Future<void> _joinWaitlist(BusinessDetail business) async {
    if (_serviceId == null) return;
    if (ref.read(currentUserProvider) == null) {
      showSnack(context, 'Iniciá sesión para anotarte en la lista de espera.');
      context.push(AppRoutes.login);
      return;
    }
    final window = await showModalBottomSheet<(int, int)>(
      context: context,
      builder: (_) => const _WaitlistWindowSheet(),
    );
    if (window == null || !mounted) return;
    try {
      await ref
          .read(deunaApiProvider)
          .joinWaitlist(
            businessId: business.id,
            serviceId: _serviceId!,
            staffId: _staffId,
            day: _date,
            fromMinute: window.$1,
            toMinute: window.$2,
          );
      if (mounted) {
        showSnack(context, 'Listo: te avisamos si se libera un espacio ese día.');
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(businessDetailProvider(widget.businessId));
    final holdMinutes = ref.watch(appInfoProvider).value?.holdMinutes ?? 10;

    return detail.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: ErrorView(error: e),
      ),
      data: (b) {
        _init(b);
        final service = b.services.where((s) => s.id == _serviceId).firstOrNull;
        final staff = b.staff.where((s) => s.id == _staffId).firstOrNull;
        final text = Theme.of(context).textTheme;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Reservar'),
                Text(b.name, style: text.bodySmall),
              ],
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 140),
            children: [
              ContentWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: DeunaSpace.md),
                    const _StepTitle(number: 1, title: '¿Qué te vas a hacer?'),
                    for (final s in b.services)
                      _ServiceOption(
                        service: s,
                        selected: s.id == _serviceId,
                        onTap: () => setState(() {
                          _serviceId = s.id;
                          _slot = null;
                        }),
                      ),
                    const SizedBox(height: DeunaSpace.xl),
                    _StepTitle(number: 2, title: 'Elegí a tu ${b.terms.staff}'),
                  ],
                ),
              ),
              _StaffPicker(
                business: b,
                selectedId: _staffId,
                onChanged: (id) => setState(() {
                  _staffId = id;
                  _slot = null;
                }),
              ),
              const SizedBox(height: DeunaSpace.xl),
              const ContentWidth(child: _StepTitle(number: 3, title: '¿Qué día?')),
              _DayPicker(
                business: b,
                selected: _date,
                maxDays: ref.watch(appInfoProvider).value?.maxDaysAhead ?? 30,
                onChanged: (d) => setState(() {
                  _date = d;
                  _slot = null;
                }),
              ),
              const SizedBox(height: DeunaSpace.xl),
              ContentWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _StepTitle(number: 4, title: '¿A qué hora?'),
                    if (_key == null)
                      const Text('Elegí un servicio primero.')
                    else
                      _SlotGrid(
                        availability: ref.watch(_availabilityProvider(_key!)),
                        selected: _slot,
                        onRetry: () => ref.invalidate(_availabilityProvider(_key!)),
                        onSelect: (slot) => setState(() => _slot = slot),
                        onWaitlist: () => _joinWaitlist(b),
                      ),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: _SummaryBar(
            service: service,
            staffName: staff?.displayName,
            date: _date,
            slot: _slot,
            busy: _holding,
            holdMinutes: holdMinutes,
            onHold: () => _hold(b),
          ),
        );
      },
    );
  }
}

class _StepTitle extends StatelessWidget {
  const _StepTitle({required this.number, required this.title});

  final int number;
  final String title;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: DeunaSpace.md),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: scheme.onSurface, shape: BoxShape.circle),
            child: Text(
              '$number',
              style: TextStyle(color: scheme.surface, fontWeight: FontWeight.w800, fontSize: 13),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceOption extends StatelessWidget {
  const _ServiceOption({required this.service, required this.selected, required this.onTap});

  final ServiceItem service;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: DeunaSpace.sm),
      child: Semantics(
        selected: selected,
        child: Material(
          color: selected ? scheme.primaryContainer : scheme.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DeunaRadius.md),
            side: BorderSide(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(DeunaRadius.md),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(DeunaSpace.lg),
              child: Row(
                children: [
                  Icon(
                    selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    color: selected ? scheme.primary : scheme.outline,
                  ),
                  const SizedBox(width: DeunaSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(service.name, style: text.titleMedium),
                        Text(formatDuration(service.durationMinutes), style: text.bodySmall),
                      ],
                    ),
                  ),
                  Text(formatColones(service.priceCrc), style: text.titleMedium),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StaffPicker extends StatelessWidget {
  const _StaffPicker({required this.business, required this.selectedId, required this.onChanged});

  final BusinessDetail business;
  final String? selectedId;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final options = <StaffItem?>[null, ...business.staff];
    return SizedBox(
      height: 150,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: DeunaSpace.gutter),
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: DeunaSpace.sm),
        itemBuilder: (context, i) {
          final s = options[i];
          final selected = s?.id == selectedId;
          final scheme = Theme.of(context).colorScheme;
          final text = Theme.of(context).textTheme;
          return SizedBox(
            width: 128,
            child: Semantics(
              selected: selected,
              button: true,
              child: Material(
                color: selected ? scheme.primaryContainer : scheme.surfaceContainerLowest,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(DeunaRadius.md),
                  side: BorderSide(
                    color: selected ? scheme.primary : scheme.outlineVariant,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(DeunaRadius.md),
                  onTap: () => onChanged(s?.id),
                  child: Padding(
                    padding: const EdgeInsets.all(DeunaSpace.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (s == null)
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: scheme.surfaceContainerHigh,
                            child: Icon(Icons.shuffle_rounded, color: scheme.onSurface),
                          )
                        else
                          InitialsAvatar(
                            name: s.displayName,
                            hue: business.accentHue + (i - 1) * 40,
                            radius: 22,
                          ),
                        const SizedBox(height: DeunaSpace.sm),
                        Text(
                          s?.displayName ?? 'Sin preferencia',
                          style: text.titleSmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const Spacer(),
                        if (s == null)
                          Text('Más horarios', style: text.bodySmall)
                        else
                          RatingBadge(average: s.ratingAverage, count: s.ratingCount, dense: true),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DayPicker extends StatelessWidget {
  const _DayPicker({
    required this.business,
    required this.selected,
    required this.maxDays,
    required this.onChanged,
  });

  final BusinessDetail business;
  final DateTime selected;
  final int maxDays;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final today = todayInCostaRica();
    final days = [for (var i = 0; i <= maxDays.clamp(1, 30); i++) today.add(Duration(days: i))];
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return SizedBox(
      height: 92,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: DeunaSpace.gutter),
        scrollDirection: Axis.horizontal,
        itemCount: days.length,
        separatorBuilder: (_, _) => const SizedBox(width: DeunaSpace.sm),
        itemBuilder: (context, i) {
          final d = days[i];
          final open = business.hoursFor(d.weekday) != null;
          final isSelected = d == selected;
          final fg = isSelected ? scheme.surface : (open ? scheme.onSurface : scheme.outline);
          return Semantics(
            selected: isSelected,
            enabled: open,
            label: '${formatLongDate(d)}${open ? '' : ', cerrado'}',
            child: Material(
              color: isSelected ? scheme.onSurface : scheme.surfaceContainerLowest,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(DeunaRadius.md),
                side: BorderSide(color: isSelected ? scheme.onSurface : scheme.outlineVariant),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(DeunaRadius.md),
                onTap: open ? () => onChanged(d) : null,
                child: SizedBox(
                  width: 64,
                  child: ExcludeSemantics(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          i == 0 ? 'Hoy' : capitalize(weekdayShort(d)),
                          style: text.labelSmall?.copyWith(color: fg),
                        ),
                        Text('${d.day}', style: text.headlineSmall?.copyWith(color: fg)),
                        Text(
                          open ? monthShort(d) : 'cerrado',
                          style: text.labelSmall?.copyWith(color: fg),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SlotGrid extends StatelessWidget {
  const _SlotGrid({
    required this.availability,
    required this.selected,
    required this.onSelect,
    required this.onRetry,
    required this.onWaitlist,
  });

  final AsyncValue<Availability> availability;
  final Slot? selected;
  final ValueChanged<Slot> onSelect;
  final VoidCallback onRetry;
  final VoidCallback onWaitlist;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return availability.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(DeunaSpace.xl),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(ApiError.from(e).message),
          TextButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
      data: (a) {
        if (!a.open) {
          return Text('Ese día no abren.', style: text.bodyMedium);
        }
        if (a.slots.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'No quedan espacios ese día. Probá otro día o con otra persona del equipo, o '
                'anotate y te avisamos si alguien cancela.',
                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: DeunaSpace.md),
              OutlinedButton.icon(
                onPressed: onWaitlist,
                icon: const Icon(Icons.notifications_active_outlined),
                label: const Text('Avisarme si se libera'),
              ),
            ],
          );
        }
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final slot in a.slots)
              ChoiceChip(
                label: Text(formatTime(slot.startsAt)),
                selected: selected?.startsAt == slot.startsAt,
                onSelected: (_) => onSelect(slot),
                selectedColor: scheme.primary,
                labelStyle: text.labelLarge?.copyWith(
                  color: selected?.startsAt == slot.startsAt ? scheme.onPrimary : scheme.onSurface,
                ),
                showCheckmark: false,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
          ],
        );
      },
    );
  }
}

class _SummaryBar extends StatelessWidget {
  const _SummaryBar({
    required this.service,
    required this.staffName,
    required this.date,
    required this.slot,
    required this.busy,
    required this.holdMinutes,
    required this.onHold,
  });

  final ServiceItem? service;
  final String? staffName;
  final DateTime date;
  final Slot? slot;
  final bool busy;
  final int holdMinutes;
  final VoidCallback onHold;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final ready = service != null && slot != null;
    return Material(
      color: scheme.surfaceContainerLowest,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: ContentWidth(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: DeunaSpace.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (ready)
                  Padding(
                    padding: const EdgeInsets.only(bottom: DeunaSpace.sm),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${service!.name} · ${capitalize(formatShortDate(date))}, '
                            '${formatTime(slot!.startsAt)}'
                            '${staffName != null ? ' · $staffName' : ''}',
                            style: text.bodyMedium,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(formatColones(service!.priceCrc), style: text.titleMedium),
                      ],
                    ),
                  ),
                FilledButton.icon(
                  onPressed: ready && !busy ? onHold : null,
                  icon: busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                        )
                      : const Icon(Icons.lock_clock_rounded),
                  label: Text(ready ? 'Apartar este espacio · $holdMinutes min' : 'Elegí una hora'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Elegir la franja de la lista de espera.
class _WaitlistWindowSheet extends StatelessWidget {
  const _WaitlistWindowSheet();

  @override
  Widget build(BuildContext context) {
    const options = [
      ('Cualquier hora', 0, 1440),
      ('En la mañana (antes de las 12)', 0, 12 * 60),
      ('En la tarde (12 a 5 p. m.)', 12 * 60, 17 * 60),
      ('Después de las 5 p. m.', 17 * 60, 1440),
    ];
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('¿A qué hora te sirve?', style: Theme.of(context).textTheme.headlineSmall),
          ),
          for (final (label, from, to) in options)
            ListTile(
              leading: const Icon(Icons.schedule_rounded),
              title: Text(label),
              onTap: () => Navigator.pop(context, (from, to)),
            ),
          const SizedBox(height: DeunaSpace.md),
        ],
      ),
    );
  }
}
