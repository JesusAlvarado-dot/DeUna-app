import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/business_cover.dart';
import '../../../core/widgets/common.dart';
import '../../auth/application/session_controller.dart';
import '../../auth/presentation/account_screens.dart';
import '../../auth/presentation/account_security.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Perfil')),
      body: user == null ? const _SignedOutProfile() : _SignedInProfile(user: user),
    );
  }
}

class _SignedOutProfile extends StatelessWidget {
  const _SignedOutProfile();

  @override
  Widget build(BuildContext context) {
    return MessageView(
      icon: Icons.person_outline_rounded,
      title: 'Entrá a tu cuenta',
      message: 'Para reservar, guardar favoritos y ver tu historial.',
      action: Column(
        children: [
          FilledButton(
            onPressed: () => context.push(AppRoutes.login),
            style: FilledButton.styleFrom(minimumSize: const Size(240, 52)),
            child: const Text('Iniciar sesión'),
          ),
          const SizedBox(height: DeunaSpace.sm),
          TextButton(
            onPressed: () => context.push(AppRoutes.register),
            child: const Text('Crear cuenta'),
          ),
        ],
      ),
    );
  }
}

class _SignedInProfile extends ConsumerWidget {
  const _SignedInProfile({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: DeunaSpace.lg),
      children: [
        ContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  InitialsAvatar(name: user.fullName, radius: 32),
                  const SizedBox(width: DeunaSpace.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.fullName, style: text.headlineSmall),
                        Text(user.email, style: text.bodyMedium),
                        if (user.phone != null) Text(user.phone!, style: text.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: DeunaSpace.xl),
              if (!user.emailVerified) ...[
                const VerifyEmailBanner(),
                const SizedBox(height: DeunaSpace.md),
              ],
              if (user.isAdmin)
                Card(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: ListTile(
                    leading: const Icon(Icons.admin_panel_settings_rounded),
                    title: const Text('Panel de administración'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.go(AppRoutes.admin),
                  ),
                ),
              if (user.isOwner)
                Card(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: ListTile(
                    leading: const Icon(Icons.storefront_rounded),
                    title: const Text('Panel de mi negocio'),
                    subtitle: const Text('Agenda, servicios, equipo y estadísticas'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.go(AppRoutes.panel),
                  ),
                ),
              const SizedBox(height: DeunaSpace.md),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.edit_outlined),
                      title: const Text('Editar mis datos'),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (_) => _EditProfileDialog(user: user),
                      ),
                    ),
                    const Divider(indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.event_note_outlined),
                      title: const Text('Mis reservas'),
                      onTap: () => context.go(AppRoutes.bookings),
                    ),
                    const Divider(indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.favorite_border_rounded),
                      title: const Text('Favoritos'),
                      onTap: () => context.go(AppRoutes.favorites),
                    ),
                    const Divider(indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.notifications_none_rounded),
                      title: const Text('Avisos'),
                      onTap: () => context.push(AppRoutes.notifications),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DeunaSpace.md),
              const Card(child: AccountSecurityTiles()),
              const SizedBox(height: DeunaSpace.md),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.description_outlined),
                      title: const Text('Términos y condiciones'),
                      onTap: () => context.push(AppRoutes.terms),
                    ),
                    const Divider(indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.privacy_tip_outlined),
                      title: const Text('Privacidad'),
                      onTap: () => context.push(AppRoutes.privacy),
                    ),
                    const Divider(indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.gavel_rounded),
                      title: const Text('Todo lo legal'),
                      subtitle: const Text('Normas, establecimientos, titular y contacto'),
                      onTap: () => context.push(AppRoutes.legal),
                    ),
                    if (user.role == Role.customer) ...[
                      const Divider(indent: 16, endIndent: 16),
                      ListTile(
                        leading: const Icon(Icons.delete_outline_rounded),
                        title: const Text('Eliminar mi cuenta'),
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (_) => const _DeleteAccountDialog(),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: DeunaSpace.md),
              Card(
                child: ListTile(
                  leading: Icon(Icons.logout_rounded, color: Theme.of(context).colorScheme.error),
                  title: Text(
                    'Cerrar sesión',
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                  onTap: () async {
                    await ref.read(sessionProvider.notifier).logout();
                    if (context.mounted) context.go(AppRoutes.welcome);
                  },
                ),
              ),
              const SizedBox(height: DeunaSpace.xl),
              Text(
                'DEUNA · Costa Rica · Hecho con pura vida',
                textAlign: TextAlign.center,
                style: text.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EditProfileDialog extends ConsumerStatefulWidget {
  const _EditProfileDialog({required this.user});

  final AppUser user;

  @override
  ConsumerState<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends ConsumerState<_EditProfileDialog> {
  late final _name = TextEditingController(text: widget.user.fullName);
  late final _phone = TextEditingController(text: widget.user.phone ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 2) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(sessionProvider.notifier)
          .updateProfile(_name.text.trim(), _phone.text.trim().isEmpty ? null : _phone.text.trim());
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mis datos'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nombre'),
          ),
          const SizedBox(height: DeunaSpace.md),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Teléfono'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _busy ? null : _save, child: const Text('Guardar')),
      ],
    );
  }
}

class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();

  @override
  ConsumerState<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() => _busy = true);
    try {
      await ref.read(sessionProvider.notifier).deleteAccount(_password.text);
      if (mounted) {
        Navigator.pop(context);
        context.go(AppRoutes.welcome);
        showSnack(context, 'Tu cuenta fue eliminada.');
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Eliminar mi cuenta'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Se cancelan tus citas futuras y se borran tus datos personales. No se puede deshacer.',
          ),
          const SizedBox(height: DeunaSpace.md),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Tu contraseña'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Volver')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: scheme.error),
          onPressed: _busy ? null : _delete,
          child: const Text('Eliminar'),
        ),
      ],
    );
  }
}
