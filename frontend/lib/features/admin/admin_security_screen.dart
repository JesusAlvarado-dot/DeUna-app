import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/formatters.dart';
import '../../core/models/models.dart';
import '../../core/network/deuna_api.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/common.dart';

final adminSecurityProvider = FutureProvider.autoDispose<SecurityOverview>(
  (ref) => ref.watch(deunaApiProvider).adminSecurity(),
);

/// Cuándo pasó algo: "Hoy, 9:30 a. m.".
String _when(DateTime instant) => '${formatRelativeDay(instant)}, ${formatTime(instant)}';

/// Panel de seguridad: IPs bloqueadas por la defensa activa y últimos eventos sospechosos.
class AdminSecurityScreen extends ConsumerWidget {
  const AdminSecurityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(adminSecurityProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Seguridad'),
        actions: [
          IconButton(
            tooltip: 'Bloquear una IP',
            icon: const Icon(Icons.block_rounded),
            onPressed: () => _blockDialog(context, ref),
          ),
        ],
      ),
      body: overview.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(adminSecurityProvider)),
        data: (o) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(adminSecurityProvider),
          child: ListView(
            padding: const EdgeInsets.only(bottom: DeunaSpace.xxl),
            children: [
              ContentWidth(
                maxWidth: Breakpoints.maxContent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _StatusCard(overview: o),
                    const SizedBox(height: DeunaSpace.xl),
                    SectionHeader('IPs bloqueadas (${o.blocked.length})'),
                    if (o.blocked.isEmpty)
                      const _Empty('Ninguna IP bloqueada en este momento.')
                    else
                      for (final b in o.blocked) _BlockTile(block: b),
                    const SizedBox(height: DeunaSpace.xl),
                    const SectionHeader('Últimos eventos'),
                    if (o.events.isEmpty)
                      const _Empty('Todavía no hay eventos de seguridad.')
                    else
                      Card(
                        child: Column(
                          children: [
                            for (final (i, e) in o.events.indexed) ...[
                              if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
                              _EventTile(event: e),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _blockDialog(BuildContext context, WidgetRef ref, {String? ip}) async {
  final ipController = TextEditingController(text: ip);
  final reason = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Bloquear una IP'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: ipController,
            decoration: const InputDecoration(labelText: 'IP'),
            keyboardType: TextInputType.text,
          ),
          const SizedBox(height: DeunaSpace.md),
          TextField(
            controller: reason,
            decoration: const InputDecoration(labelText: 'Motivo (opcional)'),
            maxLength: 150,
          ),
          Text(
            'La primera vez queda bloqueada 1 hora; si reincide, 6 h, 24 h y luego 7 días.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Volver')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Bloquear')),
      ],
    ),
  );
  final value = ipController.text.trim();
  ipController.dispose();
  final why = reason.text.trim();
  reason.dispose();
  if (ok != true || value.isEmpty || !context.mounted) return;
  try {
    await ref.read(deunaApiProvider).adminBlockIp(value, why);
    ref.invalidate(adminSecurityProvider);
    if (context.mounted) showSnack(context, 'IP $value bloqueada.');
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.overview});

  final SecurityOverview overview;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final traps = (overview.last24h['HONEYPOT'] ?? 0) + (overview.last24h['HONEYTOKEN'] ?? 0);
    final enabled = overview.enabled;
    return Card(
      color: enabled ? scheme.secondaryContainer : scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(DeunaSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(enabled ? Icons.shield_rounded : Icons.gpp_bad_rounded),
                const SizedBox(width: DeunaSpace.sm),
                Expanded(
                  child: Text(
                    enabled ? 'Defensa activa' : 'Defensa apagada',
                    style: text.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: DeunaSpace.sm),
            Text(
              enabled
                  ? 'Trampas, credenciales señuelo y bloqueo automático de IPs funcionando.'
                  : 'DEUNA no está bloqueando IPs. Revisá deuna.defense.enabled.',
              style: text.bodyMedium,
            ),
            const SizedBox(height: DeunaSpace.md),
            Wrap(
              spacing: DeunaSpace.lg,
              runSpacing: DeunaSpace.sm,
              children: [
                _Metric('${overview.blocked.length}', 'IPs bloqueadas'),
                _Metric('${overview.eventsLast24h}', 'eventos en 24 h'),
                _Metric('$traps', 'trampas activadas en 24 h'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: text.headlineSmall),
        Text(label, style: text.bodySmall),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: DeunaSpace.md),
    child: Text(message, style: Theme.of(context).textTheme.bodyMedium),
  );
}

class _BlockTile extends ConsumerWidget {
  const _BlockTile({required this.block});

  final IpBlock block;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.block_rounded),
        title: Text(block.ip),
        subtitle: Text(
          '${block.reason}\nHasta: ${_when(block.blockedUntil)} · vez ${block.timesBlocked}',
        ),
        isThreeLine: true,
        trailing: TextButton(
          onPressed: () async {
            try {
              await ref.read(deunaApiProvider).adminUnblockIp(block.ip);
              ref.invalidate(adminSecurityProvider);
              if (context.mounted) showSnack(context, 'IP ${block.ip} desbloqueada.');
            } catch (e) {
              if (context.mounted) showError(context, e);
            }
          },
          child: const Text('Desbloquear'),
        ),
      ),
    );
  }
}

class _EventTile extends ConsumerWidget {
  const _EventTile({required this.event});

  final SecurityEvent event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final (Color bg, Color fg, String label) = switch (event.severity) {
      'CRITICAL' => (scheme.error, scheme.onError, 'Crítico'),
      'HIGH' => (scheme.errorContainer, scheme.onErrorContainer, 'Alto'),
      'MEDIUM' => (scheme.tertiaryContainer, scheme.onTertiaryContainer, 'Medio'),
      _ => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant, 'Bajo'),
    };
    final where = [
      if (event.ip != null) event.ip!,
      if (event.method != null && event.path != null) '${event.method} ${event.path}',
    ].join(' · ');
    return ListTile(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
            child: Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg)),
          ),
          const SizedBox(width: DeunaSpace.sm),
          Expanded(child: Text(event.label)),
        ],
      ),
      subtitle: Text(
        [
          _when(event.occurredAt),
          if (where.isNotEmpty) where,
          if (event.detail != null) event.detail!,
        ].join('\n'),
      ),
      isThreeLine: true,
      onTap: event.ip == null ? null : () => _blockDialog(context, ref, ip: event.ip),
    );
  }
}
