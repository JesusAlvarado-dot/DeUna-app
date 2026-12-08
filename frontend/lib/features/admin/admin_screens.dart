import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/data/providers.dart';
import '../../core/format/formatters.dart';
import '../../core/models/models.dart';
import '../../core/network/deuna_api.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/common.dart';
import '../auth/application/session_controller.dart';
import '../auth/presentation/account_security.dart';
import 'admin_security_screen.dart';

final _overviewProvider = FutureProvider.autoDispose<AdminOverview>(
  (ref) => ref.watch(deunaApiProvider).adminOverview(),
);
final _businessesProvider = FutureProvider.autoDispose<List<AdminBusiness>>(
  (ref) => ref.watch(deunaApiProvider).adminBusinesses(),
);
final _promotionsProvider = FutureProvider.autoDispose<List<Promotion>>(
  (ref) => ref.watch(deunaApiProvider).adminPromotions(),
);
final _commissionProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.watch(deunaApiProvider).adminCommission(),
);
final _usersProvider = FutureProvider.autoDispose<List<AdminUser>>(
  (ref) => ref.watch(deunaApiProvider).adminUsers(),
);
final _bookingsProvider = FutureProvider.autoDispose<List<AdminBooking>>(
  (ref) => ref.watch(deunaApiProvider).adminBookings(),
);

String _statusLabel(String status) => switch (status) {
  'ACTIVE' => 'Publicada',
  'PENDING' => 'Pendiente',
  'SUSPENDED' => 'Suspendida',
  _ => status,
};

String _roleLabel(String role) => switch (role) {
  'CUSTOMER' => 'Clientes',
  'BUSINESS_OWNER' => 'Dueños',
  'STAFF' => 'Personal',
  'ADMIN' => 'Administración',
  _ => role,
};

class _AdminScaffold extends ConsumerWidget {
  const _AdminScaffold({required this.title, required this.body, this.fab});

  final String title;
  final Widget body;
  final Widget? fab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'Seguridad',
            icon: const Icon(Icons.shield_outlined),
            onPressed: () => context.go(AppRoutes.adminSecurity),
          ),
          PopupMenuButton<String>(
            tooltip: 'Cuenta',
            icon: const Icon(Icons.account_circle_outlined),
            onSelected: (v) async {
              if (v == 'clave') await showChangePasswordDialog(context);
              if (v == 'todos' && context.mounted) await confirmLogoutEverywhere(context, ref);
              if (v == 'salir') {
                await ref.read(sessionProvider.notifier).logout();
                if (context.mounted) context.go(AppRoutes.welcome);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'clave', child: Text('Cambiar contraseña')),
              PopupMenuItem(value: 'todos', child: Text('Cerrar sesión en todos lados')),
              PopupMenuItem(value: 'salir', child: Text('Cerrar sesión')),
            ],
          ),
        ],
      ),
      floatingActionButton: fab,
      body: body,
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value, {this.footnote});

  final String label;
  final String value;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(DeunaSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: text.headlineMedium),
            Text(label, style: text.bodyMedium),
            if (footnote != null)
              Text(
                footnote!,
                style: text.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Widget _grid(List<Widget> tiles) => LayoutBuilder(
  builder: (context, constraints) {
    final columns = constraints.maxWidth >= 900 ? 4 : (constraints.maxWidth >= 560 ? 3 : 2);
    const gap = DeunaSpace.md;
    final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [for (final t in tiles) SizedBox(width: width, child: t)],
    );
  },
);

// ---------- Resumen ----------

class AdminOverviewScreen extends ConsumerWidget {
  const AdminOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(_overviewProvider);
    final promotions = ref.watch(_promotionsProvider).value ?? const <Promotion>[];
    final active = promotions.where((p) => p.active).firstOrNull;
    return _AdminScaffold(
      title: 'DEUNA · Resumen',
      body: overview.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(_overviewProvider)),
        data: (o) {
          final completed = o.monthBookingsByStatus['COMPLETED'] ?? 0;
          final noShows = o.monthBookingsByStatus['NO_SHOW'] ?? 0;
          final total = o.monthBookingsByStatus.values.fold<int>(0, (a, b) => a + b);
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(_overviewProvider);
              ref.invalidate(_promotionsProvider);
            },
            child: ListView(
              padding: const EdgeInsets.only(bottom: DeunaSpace.xxl),
              children: [
                ContentWidth(
                  maxWidth: Breakpoints.maxContent,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SecuritySummary(),
                      const SizedBox(height: DeunaSpace.xl),
                      const SectionHeader('Este mes'),
                      _grid([
                        _Tile(
                          'Reservas',
                          '$total',
                          footnote: '$completed completadas · $noShows ausencias',
                        ),
                        _Tile('Facturado en negocios', formatColones(o.monthRevenueCrc)),
                        _Tile(
                          'Comisión DEUNA',
                          formatColones(o.monthCommissionCrc),
                          footnote: 'Registrada, sin cobro automático',
                        ),
                        _Tile(
                          'Subsidiado',
                          formatColones(o.monthSubsidyCrc),
                          footnote: '${o.monthSubsidized} citas cubiertas',
                        ),
                        _Tile('Clientes nuevos', '${o.newCustomersThisMonth}'),
                      ]),
                      const SizedBox(height: DeunaSpace.xl),
                      const SectionHeader('Plataforma'),
                      _grid([
                        for (final e in o.usersByRole.entries)
                          _Tile(_roleLabel(e.key), '${e.value}'),
                        for (final e in o.businessesByStatus.entries)
                          _Tile('Negocios ${_statusLabel(e.key).toLowerCase()}s', '${e.value}'),
                      ]),
                      if (active != null) ...[
                        const SizedBox(height: DeunaSpace.xl),
                        const SectionHeader('Promoción activa'),
                        _PromotionUsage(promotion: active),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Resumen de seguridad en el inicio de la administración: abre el panel completo.
class _SecuritySummary extends ConsumerWidget {
  const _SecuritySummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final security = ref.watch(adminSecurityProvider).value;
    final scheme = Theme.of(context).colorScheme;
    final blocked = security?.blocked.length ?? 0;
    final events = security?.eventsLast24h ?? 0;
    final alert = blocked > 0;
    return Card(
      color: alert ? scheme.errorContainer : null,
      child: ListTile(
        leading: Icon(alert ? Icons.gpp_maybe_rounded : Icons.shield_rounded),
        title: const Text('Seguridad'),
        subtitle: Text(
          security == null
              ? 'Trampas, IPs bloqueadas y eventos sospechosos'
              : '$blocked IP(s) bloqueada(s) · $events evento(s) en 24 h',
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.go(AppRoutes.adminSecurity),
      ),
    );
  }
}

class _PromotionUsage extends StatelessWidget {
  const _PromotionUsage({required this.promotion});

  final Promotion promotion;

  @override
  Widget build(BuildContext context) {
    final p = promotion;
    final text = Theme.of(context).textTheme;
    Widget bar(String label, int used, int max, {String Function(int)? format}) {
      final f = format ?? (v) => '$v';
      return Padding(
        padding: const EdgeInsets.only(bottom: DeunaSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(label, style: text.bodyMedium)),
                Text('${f(used)} de ${f(max)}', style: text.titleSmall),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: max == 0 ? 0 : (used / max).clamp(0, 1),
                minHeight: 8,
                semanticsLabel: label,
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(DeunaSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(p.name, style: text.titleMedium),
            Text(
              '${formatShortDate(p.startsOn)} al ${formatShortDate(p.endsOn)} · '
              '${p.businesses.length} de ${p.maxBusinesses} negocios',
              style: text.bodySmall,
            ),
            const SizedBox(height: DeunaSpace.lg),
            bar(
              'Presupuesto de subsidios',
              p.subsidySpentCrc,
              p.subsidyBudgetCrc,
              format: formatColones,
            ),
            bar('Citas subsidiadas este mes', p.subsidizedThisMonth, p.maxPerMonth),
            bar('Citas subsidiadas en total', p.subsidizedTotal, p.maxTotal),
            Text(
              'Presupuesto total de lanzamiento: ${formatColones(p.launchBudgetCrc)} · '
              'quedan ${formatColones(p.subsidyRemainingCrc)} para subsidios.',
              style: text.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- Negocios ----------

class AdminBusinessesScreen extends ConsumerWidget {
  const AdminBusinessesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(_businessesProvider);
    final promotions = ref.watch(_promotionsProvider).value ?? const <Promotion>[];
    final launch = promotions.firstOrNull;
    return _AdminScaffold(
      title: 'Negocios',
      fab: FloatingActionButton.extended(
        onPressed: () =>
            showDialog<void>(context: context, builder: (_) => const _NewBusinessDialog()),
        icon: const Icon(Icons.add_business_rounded),
        label: const Text('Registrar negocio'),
      ),
      body: list.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(_businessesProvider)),
        data: (items) => ListView(
          padding: const EdgeInsets.only(top: DeunaSpace.sm, bottom: 100),
          children: [
            for (final b in items)
              ContentWidth(
                maxWidth: Breakpoints.maxContent,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: DeunaSpace.sm),
                  child: _BusinessRow(business: b, launch: launch),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BusinessRow extends ConsumerWidget {
  const _BusinessRow({required this.business, required this.launch});

  final AdminBusiness business;
  final Promotion? launch;

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() action,
    String done,
  ) async {
    try {
      await action();
      ref.invalidate(_businessesProvider);
      ref.invalidate(_promotionsProvider);
      ref.invalidate(_overviewProvider);
      if (context.mounted) showSnack(context, done);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = business;
    final api = ref.read(deunaApiProvider);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final enrolled = launch?.businesses.any((x) => x.id == b.id) ?? false;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(DeunaSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(b.name, style: text.titleMedium)),
                Chip(label: Text(_statusLabel(b.status))),
              ],
            ),
            Text(
              '${CategoryTerms.cap(b.terms.place)} · ${b.area} · ${b.ownerName} (${b.ownerEmail})',
              style: text.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              '${b.monthCompleted} citas completadas este mes · ${formatRating(b.ratingAverage)}'
              ' (${b.ratingCount})${enrolled ? ' · fundadora' : ''}',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: DeunaSpace.sm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (b.status != 'ACTIVE')
                  FilledButton.tonal(
                    onPressed: () => _run(
                      context,
                      ref,
                      () => api.adminSetBusinessStatus(b.id, approve: true),
                      '${b.name} quedó publicada.',
                    ),
                    child: const Text('Aprobar y publicar'),
                  ),
                if (b.status == 'ACTIVE')
                  OutlinedButton(
                    onPressed: () async {
                      final ok = await confirmDialog(
                        context,
                        title: '¿Suspender ${b.name}?',
                        message: 'Deja de aparecer y no recibe reservas nuevas.',
                        confirmLabel: 'Suspender',
                        destructive: true,
                      );
                      if (ok && context.mounted) {
                        await _run(
                          context,
                          ref,
                          () => api.adminSetBusinessStatus(b.id, approve: false),
                          '${b.name} quedó suspendida.',
                        );
                      }
                    },
                    child: const Text('Suspender'),
                  ),
                if (launch != null)
                  OutlinedButton.icon(
                    onPressed: () => _run(
                      context,
                      ref,
                      () => api.adminEnroll(launch!.id, b.id, enroll: !enrolled),
                      enrolled ? 'Se quitó de la promoción.' : 'Inscrita como fundadora.',
                    ),
                    icon: Icon(enrolled ? Icons.star_rounded : Icons.star_outline_rounded),
                    label: Text(enrolled ? 'Quitar de fundadoras' : 'Hacer fundadora'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NewBusinessDialog extends ConsumerStatefulWidget {
  const _NewBusinessDialog();

  @override
  ConsumerState<_NewBusinessDialog> createState() => _NewBusinessDialogState();
}

class _NewBusinessDialogState extends ConsumerState<_NewBusinessDialog> {
  final _form = GlobalKey<FormState>();
  final _c = {
    for (final k in [
      'name',
      'ownerName',
      'ownerEmail',
      'phone',
      'address',
      'district',
      'canton',
      'province',
      'latitude',
      'longitude',
    ])
      k: TextEditingController(),
  };
  CategoryTerms _category = CategoryTerms.barberia;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(deunaApiProvider).adminCreateBusiness({
        'categorySlug': _category.slug,
        for (final e in _c.entries)
          if (e.key != 'latitude' && e.key != 'longitude') e.key: e.value.text.trim(),
        'latitude': double.parse(_c['latitude']!.text.replaceAll(',', '.')),
        'longitude': double.parse(_c['longitude']!.text.replaceAll(',', '.')),
      });
      ref.invalidate(_businessesProvider);
      if (mounted) {
        Navigator.pop(context);
        showSnack(
          context,
          '${CategoryTerms.cap(_category.place)} ${_category.agree('registrad')}. Le enviamos al '
          'dueño el enlace para entrar.',
        );
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(String key, String label, {bool required = true, TextInputType? type}) => Padding(
    padding: const EdgeInsets.only(bottom: DeunaSpace.md),
    child: TextFormField(
      controller: _c[key],
      keyboardType: type,
      decoration: InputDecoration(labelText: label),
      validator: (v) {
        if (!required) return null;
        if (v == null || v.trim().isEmpty) return 'Obligatorio.';
        if (type == const TextInputType.numberWithOptions(decimal: true, signed: true) &&
            double.tryParse(v.replaceAll(',', '.')) == null) {
          return 'Número inválido.';
        }
        return null;
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    const coord = TextInputType.numberWithOptions(decimal: true, signed: true);
    return AlertDialog(
      title: const Text('Registrar negocio'),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: DeunaSpace.md),
                  child: SegmentedButton<CategoryTerms>(
                    showSelectedIcon: false,
                    segments: [
                      for (final t in CategoryTerms.active)
                        ButtonSegment(
                          value: t,
                          icon: Icon(t.icon, size: 18),
                          label: Text(CategoryTerms.cap(t.place)),
                        ),
                    ],
                    selected: {_category},
                    onSelectionChanged: (v) => setState(() => _category = v.first),
                  ),
                ),
                _field('name', 'Nombre del negocio'),
                _field('ownerName', 'Nombre del dueño'),
                _field('ownerEmail', 'Correo del dueño', type: TextInputType.emailAddress),
                _field('phone', 'Teléfono', required: false, type: TextInputType.phone),
                _field('address', 'Dirección (señas)'),
                _field('district', 'Distrito', required: false),
                _field('canton', 'Cantón', required: false),
                _field('province', 'Provincia', required: false),
                Row(
                  children: [
                    Expanded(child: _field('latitude', 'Latitud', type: coord)),
                    const SizedBox(width: DeunaSpace.md),
                    Expanded(child: _field('longitude', 'Longitud', type: coord)),
                  ],
                ),
                Text(
                  'Queda pendiente hasta que la apruebes. El dueño recibe un correo para crear su '
                  'contraseña y cargar servicios, equipo, horario y fotos.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _busy ? null : _save, child: const Text('Registrar')),
      ],
    );
  }
}

// ---------- Promoción ----------

class AdminPromotionScreen extends ConsumerWidget {
  const AdminPromotionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final promotions = ref.watch(_promotionsProvider);
    return _AdminScaffold(
      title: 'Promoción de lanzamiento',
      body: promotions.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(_promotionsProvider)),
        data: (list) => ListView(
          padding: const EdgeInsets.only(bottom: DeunaSpace.xxl),
          children: [
            for (final p in list)
              ContentWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: DeunaSpace.md),
                    _PromotionUsage(promotion: p),
                    const SizedBox(height: DeunaSpace.lg),
                    _PromotionForm(key: ValueKey(p.id), promotion: p),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PromotionForm extends ConsumerStatefulWidget {
  const _PromotionForm({super.key, required this.promotion});

  final Promotion promotion;

  @override
  ConsumerState<_PromotionForm> createState() => _PromotionFormState();
}

class _PromotionFormState extends ConsumerState<_PromotionForm> {
  late final p = widget.promotion;
  late bool _active = p.active;
  late DateTime _starts = p.startsOn;
  late DateTime _ends = p.endsOn;
  late final _name = TextEditingController(text: p.name);
  late final _numbers = {
    'maxBusinesses': TextEditingController(text: '${p.maxBusinesses}'),
    'maxPerBusinessMonth': TextEditingController(text: '${p.maxPerBusinessMonth}'),
    'maxPerMonth': TextEditingController(text: '${p.maxPerMonth}'),
    'maxTotal': TextEditingController(text: '${p.maxTotal}'),
    'subsidyBudgetCrc': TextEditingController(text: '${p.subsidyBudgetCrc}'),
    'launchBudgetCrc': TextEditingController(text: '${p.launchBudgetCrc}'),
  };
  bool _busy = false;

  static const _labels = {
    'maxBusinesses': 'Negocios fundadores (máx.)',
    'maxPerBusinessMonth': 'Citas subsidiadas por negocio al mes',
    'maxPerMonth': 'Citas subsidiadas por mes (todas)',
    'maxTotal': 'Citas subsidiadas en total',
    'subsidyBudgetCrc': 'Presupuesto de subsidios (₡)',
    'launchBudgetCrc': 'Presupuesto total de lanzamiento (₡)',
  };

  @override
  void dispose() {
    _name.dispose();
    for (final c in _numbers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: start ? _starts : _ends,
      firstDate: DateTime(2025),
      lastDate: DateTime(2035),
    );
    if (picked != null) setState(() => start ? _starts = picked : _ends = picked);
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await ref.read(deunaApiProvider).adminUpdatePromotion(p.id, {
        'name': _name.text.trim(),
        'active': _active,
        'startsOn': isoDate(_starts),
        'endsOn': isoDate(_ends),
        for (final e in _numbers.entries) e.key: int.tryParse(e.value.text) ?? 0,
      });
      ref.invalidate(_promotionsProvider);
      if (mounted) showSnack(context, 'Promoción guardada.');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(DeunaSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Promoción activa'),
              subtitle: const Text('Las citas completadas de las fundadoras no pagan comisión.'),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: DeunaSpace.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _pick(true),
                    child: Text('Desde ${formatShortDate(_starts)}'),
                  ),
                ),
                const SizedBox(width: DeunaSpace.md),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _pick(false),
                    child: Text('Hasta ${formatShortDate(_ends)}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: DeunaSpace.md),
            for (final e in _numbers.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: DeunaSpace.md),
                child: TextField(
                  controller: e.value,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(labelText: _labels[e.key]),
                ),
              ),
            FilledButton(onPressed: _busy ? null : _save, child: const Text('Guardar promoción')),
          ],
        ),
      ),
    );
  }
}

// ---------- Actividad ----------

class AdminActivityScreen extends ConsumerWidget {
  const AdminActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = ref.watch(_usersProvider);
    final bookings = ref.watch(_bookingsProvider);
    final text = Theme.of(context).textTheme;
    return DefaultTabController(
      length: 2,
      child: _AdminScaffold(
        title: 'Actividad',
        body: Column(
          children: [
            const TabBar(
              tabs: [
                Tab(text: 'Reservas'),
                Tab(text: 'Usuarios'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  bookings.when(
                    loading: () => const LoadingView(),
                    error: (e, _) =>
                        ErrorView(error: e, onRetry: () => ref.invalidate(_bookingsProvider)),
                    data: (list) => ListView.separated(
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (_, i) {
                        final b = list[i];
                        return ContentWidth(
                          maxWidth: Breakpoints.maxContent,
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('${b.businessName} · ${b.serviceName}'),
                            subtitle: Text(
                              '${b.customerName} · ${formatRelativeDay(b.startsAt)}, ${formatTime(b.startsAt)}'
                              '${b.commissionCrc != null ? ' · comisión ${formatColones(b.commissionCrc!)}${b.subsidized ? ' (subsidiada)' : ''}' : ''}',
                            ),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                StatusPill(b.status),
                                Text(formatColones(b.priceCrc), style: text.labelMedium),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  users.when(
                    loading: () => const LoadingView(),
                    error: (e, _) =>
                        ErrorView(error: e, onRetry: () => ref.invalidate(_usersProvider)),
                    data: (list) => ListView.separated(
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (_, i) {
                        final u = list[i];
                        return ContentWidth(
                          maxWidth: Breakpoints.maxContent,
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(u.fullName),
                            subtitle: Text('${u.email} · ${_roleLabel(u.role)}'),
                            trailing: Icon(
                              u.emailVerified
                                  ? Icons.verified_rounded
                                  : Icons.hourglass_empty_rounded,
                              semanticLabel: u.emailVerified
                                  ? 'Correo confirmado'
                                  : 'Correo sin confirmar',
                            ),
                          ),
                        );
                      },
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

// ---------- Configuración ----------

class AdminSettingsScreen extends ConsumerStatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  ConsumerState<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends ConsumerState<AdminSettingsScreen> {
  final _percent = TextEditingController();
  bool _loaded = false;

  @override
  void dispose() {
    _percent.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final commission = ref.watch(_commissionProvider);
    final categories = ref.watch(categoriesProvider).value ?? const <Category>[];
    final text = Theme.of(context).textTheme;
    if (!_loaded && commission.hasValue) {
      _loaded = true;
      _percent.text = (commission.value! / 100).toStringAsFixed(
        commission.value! % 100 == 0 ? 0 : 2,
      );
    }
    return _AdminScaffold(
      title: 'Configuración',
      body: ListView(
        padding: const EdgeInsets.only(bottom: DeunaSpace.xxl),
        children: [
          ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader('Comisión por cita completada'),
                Text(
                  'Se aplica a las citas que se completen desde ahora; las anteriores no cambian.',
                  style: text.bodySmall,
                ),
                const SizedBox(height: DeunaSpace.md),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _percent,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Porcentaje', suffixText: '%'),
                      ),
                    ),
                    const SizedBox(width: DeunaSpace.md),
                    FilledButton(
                      onPressed: () async {
                        final value = double.tryParse(_percent.text.replaceAll(',', '.'));
                        if (value == null) return;
                        try {
                          await ref
                              .read(deunaApiProvider)
                              .adminSetCommission((value * 100).round());
                          ref.invalidate(_commissionProvider);
                          if (context.mounted) showSnack(context, 'Comisión actualizada.');
                        } catch (e) {
                          if (context.mounted) showError(context, e);
                        }
                      },
                      child: const Text('Guardar'),
                    ),
                  ],
                ),
                const SizedBox(height: DeunaSpace.xxl),
                const SectionHeader('Categorías'),
                Card(
                  child: Column(
                    children: [
                      for (final c in categories)
                        SwitchListTile(
                          title: Text(c.name),
                          subtitle: Text(c.active ? 'Visible en la app' : 'Aparece como "pronto"'),
                          value: c.active,
                          onChanged: (v) async {
                            try {
                              await ref.read(deunaApiProvider).adminSetCategory(c.slug, v);
                              ref.invalidate(categoriesProvider);
                            } catch (e) {
                              if (context.mounted) showError(context, e);
                            }
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
