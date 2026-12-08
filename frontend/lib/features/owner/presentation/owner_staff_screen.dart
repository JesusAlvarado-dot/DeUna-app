import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../../../core/network/deuna_api.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/business_cover.dart';
import '../../../core/widgets/common.dart';
import '../application/owner_providers.dart';

/// Equipo del negocio (barberos, manicuristas…).
class OwnerStaffScreen extends ConsumerWidget {
  const OwnerStaffScreen({super.key});

  Future<void> _edit(BuildContext context, [StaffItem? member]) => showDialog<void>(
    context: context,
    builder: (_) => _StaffDialog(member: member),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = ref.watch(ownerBusinessProvider);
    final terms = CategoryTerms.of(business.value?.categorySlug);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Equipo')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: Text('Agregar ${terms.staff}'),
      ),
      body: business.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(ownerBusinessProvider)),
        data: (b) => b.staff.isEmpty
            ? MessageView(
                icon: Icons.groups_outlined,
                title: 'Agregá a tu equipo',
                message: 'Los clientes eligen a su ${terms.staff} preferido al reservar.',
              )
            : ListView(
                padding: const EdgeInsets.only(top: DeunaSpace.sm, bottom: 100),
                children: [
                  for (final (i, s) in b.staff.indexed)
                    ContentWidth(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: DeunaSpace.sm),
                        child: Card(
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                            leading: InitialsAvatar(name: s.displayName, hue: b.accentHue + i * 40),
                            title: Text(s.displayName),
                            subtitle: Text(
                              s.active
                                  ? (s.specialty ?? CategoryTerms.cap(terms.staff))
                                  : 'No disponible para reservas',
                              style: TextStyle(color: s.active ? null : scheme.error),
                            ),
                            trailing: const Icon(Icons.edit_outlined),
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

class _StaffDialog extends ConsumerStatefulWidget {
  const _StaffDialog({this.member});

  final StaffItem? member;

  @override
  ConsumerState<_StaffDialog> createState() => _StaffDialogState();
}

class _StaffDialogState extends ConsumerState<_StaffDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.member?.displayName);
  late final _specialty = TextEditingController(text: widget.member?.specialty);
  late final _bio = TextEditingController(text: widget.member?.bio);
  late bool _active = widget.member?.active ?? true;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _specialty.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(deunaApiProvider).saveStaff(widget.member?.id, {
        'displayName': _name.text.trim(),
        'specialty': _specialty.text.trim(),
        'bio': _bio.text.trim(),
        'active': _active,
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
      title: '¿Quitar del equipo?',
      message: 'Deja de aparecer para reservar. Sus citas existentes se mantienen.',
      confirmLabel: 'Quitar',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(deunaApiProvider).deleteStaff(widget.member!.id);
      ref.invalidate(ownerBusinessProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        '${widget.member == null ? 'Agregar' : 'Editar'} '
        '${CategoryTerms.of(ref.read(ownerBusinessProvider).value?.categorySlug).staff}',
      ),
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
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Escribí un nombre.' : null,
                ),
                const SizedBox(height: DeunaSpace.md),
                TextFormField(
                  controller: _specialty,
                  decoration: InputDecoration(
                    labelText: 'Especialidad',
                    hintText: ref.read(ownerBusinessProvider).value?.categorySlug == 'unas'
                        ? 'Semipermanente, nail art…'
                        : 'Fades, barba…',
                  ),
                ),
                const SizedBox(height: DeunaSpace.md),
                TextFormField(
                  controller: _bio,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Presentación (opcional)'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Disponible para reservas'),
                  value: _active,
                  onChanged: (v) => setState(() => _active = v),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        if (widget.member != null)
          TextButton(
            onPressed: _busy ? null : _delete,
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            child: const Text('Quitar'),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _busy ? null : _save, child: const Text('Guardar')),
      ],
    );
  }
}
