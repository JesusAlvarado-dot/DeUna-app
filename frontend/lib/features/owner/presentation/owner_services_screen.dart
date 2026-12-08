import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../core/models/models.dart';
import '../../../core/network/deuna_api.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/common.dart';
import '../application/owner_providers.dart';

/// Servicios y precios del negocio.
class OwnerServicesScreen extends ConsumerWidget {
  const OwnerServicesScreen({super.key});

  Future<void> _edit(BuildContext context, [ServiceItem? service]) => showDialog<void>(
    context: context,
    builder: (_) => _ServiceDialog(service: service),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = ref.watch(ownerBusinessProvider);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Servicios y precios')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nuevo servicio'),
      ),
      body: business.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(ownerBusinessProvider)),
        data: (b) => b.services.isEmpty
            ? MessageView(
                icon: b.terms.icon,
                title: 'Agregá tu primer servicio',
                message: 'Los clientes solo pueden reservar servicios activos.',
              )
            : ListView(
                padding: const EdgeInsets.only(top: DeunaSpace.sm, bottom: 100),
                children: [
                  for (final s in b.services)
                    ContentWidth(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: DeunaSpace.sm),
                        child: Card(
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                            title: Text(s.name, style: text.titleMedium),
                            subtitle: Text(
                              '${formatDuration(s.durationMinutes)}${s.active ? '' : ' · oculto'}',
                              style: TextStyle(color: s.active ? null : scheme.error),
                            ),
                            trailing: Text(formatColones(s.priceCrc), style: text.titleMedium),
                            onTap: () => _edit(context, s),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _ServiceDialog extends ConsumerStatefulWidget {
  const _ServiceDialog({this.service});

  final ServiceItem? service;

  @override
  ConsumerState<_ServiceDialog> createState() => _ServiceDialogState();
}

class _ServiceDialogState extends ConsumerState<_ServiceDialog> {
  static const _durations = [15, 20, 30, 45, 60, 75, 90, 120];

  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.service?.name);
  late final _description = TextEditingController(text: widget.service?.description);
  late final _price = TextEditingController(text: widget.service?.priceCrc.toString());
  late int _duration = widget.service?.durationMinutes ?? 30;
  late bool _active = widget.service?.active ?? true;

  /// Solo los tipos de la categoría del negocio (un salón no ve "Fade").
  late final List<ServiceKind> _kinds = CategoryTerms.of(
    ref.read(ownerBusinessProvider).value?.categorySlug,
  ).kinds;
  late ServiceKind _kind = widget.service?.kind ?? _kinds.first;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(deunaApiProvider).saveService(widget.service?.id, {
        'name': _name.text.trim(),
        'description': _description.text.trim(),
        'durationMinutes': _duration,
        'priceCrc': int.parse(_price.text),
        'active': _active,
        'kind': _kind.api,
      });
      ref.invalidate(ownerBusinessProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(
      context,
      title: '¿Eliminar servicio?',
      message: 'Deja de aparecer para los clientes. Las reservas existentes no cambian.',
      confirmLabel: 'Eliminar',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(deunaApiProvider).deleteService(widget.service!.id);
      ref.invalidate(ownerBusinessProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final durations = {..._durations, _duration}.toList()..sort();
    return AlertDialog(
      title: Text(widget.service == null ? 'Nuevo servicio' : 'Editar servicio'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Escribí un nombre.' : null,
                ),
                const SizedBox(height: DeunaSpace.md),
                TextFormField(
                  controller: _description,
                  decoration: const InputDecoration(labelText: 'Descripción (opcional)'),
                ),
                const SizedBox(height: DeunaSpace.md),
                TextFormField(
                  controller: _price,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Precio en colones',
                    prefixText: '₡ ',
                  ),
                  validator: (v) {
                    final value = int.tryParse(v ?? '');
                    if (value == null) return 'Escribí el precio.';
                    if (value > 10000000) return 'El precio es demasiado alto.';
                    return null;
                  },
                ),
                const SizedBox(height: DeunaSpace.md),
                DropdownButtonFormField<int>(
                  initialValue: _duration,
                  decoration: const InputDecoration(labelText: 'Duración'),
                  items: [
                    for (final d in durations)
                      DropdownMenuItem(value: d, child: Text(formatDuration(d))),
                  ],
                  onChanged: (v) => setState(() => _duration = v ?? _duration),
                ),
                const SizedBox(height: DeunaSpace.md),
                DropdownButtonFormField<ServiceKind>(
                  initialValue: _kind,
                  decoration: const InputDecoration(
                    labelText: 'Tipo de servicio',
                    helperText: 'Para que aparezca en "De una" junto a servicios parecidos.',
                    helperMaxLines: 2,
                  ),
                  items: [
                    for (final k in {..._kinds, _kind})
                      DropdownMenuItem(value: k, child: Text(k.label)),
                  ],
                  onChanged: (v) => setState(() => _kind = v ?? _kind),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Visible para reservar'),
                  value: _active,
                  onChanged: (v) => setState(() => _active = v),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        if (widget.service != null)
          TextButton(
            onPressed: _busy ? null : _delete,
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            child: const Text('Eliminar'),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _busy ? null : _save, child: const Text('Guardar')),
      ],
    );
  }
}
