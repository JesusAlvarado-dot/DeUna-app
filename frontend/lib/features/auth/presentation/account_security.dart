import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/common.dart';
import '../application/session_controller.dart';

/// Cambiar la contraseña con la actual. Las demás sesiones se cierran solas.
Future<void> showChangePasswordDialog(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const ChangePasswordDialog());

/// Confirma y cierra la sesión en todos los dispositivos (este incluido).
Future<void> confirmLogoutEverywhere(BuildContext context, WidgetRef ref) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(Icons.devices_other_rounded),
      title: const Text('Cerrar sesión en todos lados'),
      content: const Text(
        'Se cierra tu sesión en este y en todos los dispositivos donde hayas entrado. '
        'Usalo si perdiste el celular o si creés que alguien más entró a tu cuenta.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Volver')),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Cerrar en todos'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  try {
    await ref.read(sessionProvider.notifier).logoutEverywhere();
    if (context.mounted) {
      context.go(AppRoutes.welcome);
      showSnack(context, 'Cerramos tu sesión en todos los dispositivos.');
    }
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

/// Opciones de seguridad de la cuenta para las tarjetas del perfil.
class AccountSecurityTiles extends ConsumerWidget {
  const AccountSecurityTiles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.password_rounded),
          title: const Text('Cambiar contraseña'),
          onTap: () => showChangePasswordDialog(context),
        ),
        const Divider(indent: 16, endIndent: 16),
        ListTile(
          leading: const Icon(Icons.devices_other_rounded),
          title: const Text('Cerrar sesión en todos lados'),
          subtitle: const Text('Si perdiste un dispositivo o ves algo raro'),
          onTap: () => confirmLogoutEverywhere(context, ref),
        ),
      ],
    );
  }
}

class ChangePasswordDialog extends ConsumerStatefulWidget {
  const ChangePasswordDialog({super.key});

  @override
  ConsumerState<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends ConsumerState<ChangePasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _repeat = TextEditingController();
  bool _busy = false;
  ApiError? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).changePassword(_current.text, _next.text);
      if (mounted) {
        Navigator.pop(context);
        showSnack(context, 'Listo. Cambiamos tu contraseña y cerramos las otras sesiones.');
      }
    } catch (e) {
      if (mounted) setState(() => _error = ApiError.from(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Cambiar contraseña'),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _current,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                decoration: const InputDecoration(labelText: 'Contraseña actual'),
                validator: (v) => (v == null || v.isEmpty) ? 'Escribí tu contraseña actual.' : null,
              ),
              const SizedBox(height: DeunaSpace.md),
              TextFormField(
                controller: _next,
                obscureText: true,
                autofillHints: const [AutofillHints.newPassword],
                decoration: const InputDecoration(
                  labelText: 'Contraseña nueva',
                  helperText: 'Mínimo 8 caracteres. Una frase es más segura que una palabra.',
                  helperMaxLines: 2,
                ),
                validator: (v) => (v == null || v.length < 8 || v.length > 72)
                    ? 'Entre 8 y 72 caracteres.'
                    : null,
              ),
              const SizedBox(height: DeunaSpace.md),
              TextFormField(
                controller: _repeat,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Repetí la contraseña nueva'),
                validator: (v) => v != _next.text ? 'No coincide con la nueva.' : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: DeunaSpace.md),
                Text(
                  _error!.fields['newPassword'] ?? _error!.message,
                  style: TextStyle(color: scheme.error, fontWeight: FontWeight.w600),
                ),
              ],
              const SizedBox(height: DeunaSpace.sm),
              Text(
                'Al cambiarla se cierra tu sesión en los demás dispositivos.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Volver')),
        FilledButton(onPressed: _busy ? null : _save, child: const Text('Cambiar')),
      ],
    );
  }
}
