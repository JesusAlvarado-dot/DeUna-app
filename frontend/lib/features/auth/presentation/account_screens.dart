import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/deuna_api.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/common.dart';
import '../application/session_controller.dart';
import 'auth_layout.dart';

/// "¿Olvidaste tu contraseña?": pide el correo y siempre responde igual.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _email = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(deunaApiProvider).forgotPassword(_email.text.trim());
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) {
      return AuthLayout(
        title: 'Revisá tu correo',
        subtitle:
            'Si ${_email.text.trim()} tiene una cuenta en DEUNA, te enviamos un enlace para crear '
            'una contraseña nueva. Sirve por 1 hora.',
        child: FilledButton(
          onPressed: () => context.go(AppRoutes.login),
          child: const Text('Volver a iniciar sesión'),
        ),
      );
    }
    return AuthLayout(
      title: '¿Olvidaste tu contraseña?',
      subtitle: 'Escribí tu correo y te mandamos un enlace para crear una nueva.',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Correo',
                prefixIcon: Icon(Icons.mail_outline_rounded),
              ),
              validator: (v) =>
                  (v == null || !v.contains('@')) ? 'Escribí un correo válido.' : null,
            ),
            const SizedBox(height: DeunaSpace.xl),
            FilledButton(onPressed: _busy ? null : _submit, child: const Text('Enviar enlace')),
          ],
        ),
      ),
    );
  }
}

/// Crear una contraseña nueva desde el enlace del correo (también sirve para activar
/// cuentas invitadas: dueños y administradores).
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, required this.token});

  final String? token;

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).resetPassword(widget.token!, _password.text);
      if (mounted) showSnack(context, 'Listo: tu contraseña quedó guardada.');
      // El router lleva a cada rol a su inicio.
    } catch (e) {
      if (mounted) setState(() => _error = ApiError.from(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.token == null || widget.token!.isEmpty) {
      return AuthLayout(
        title: 'Enlace incompleto',
        subtitle: 'Abrí el enlace completo del correo, o pedí uno nuevo.',
        child: FilledButton(
          onPressed: () => context.go(AppRoutes.forgotPassword),
          child: const Text('Pedir un enlace nuevo'),
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return AuthLayout(
      title: 'Creá tu contraseña',
      subtitle: 'Mínimo 8 caracteres. Después entrás directo a DEUNA.',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _password,
              obscureText: _obscure,
              autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(
                labelText: 'Contraseña nueva',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Mostrar contraseña' : 'Ocultar contraseña',
                  icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: (v) => (v == null || v.length < 8) ? 'Mínimo 8 caracteres.' : null,
            ),
            const SizedBox(height: DeunaSpace.md),
            TextFormField(
              controller: _confirm,
              obscureText: _obscure,
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Repetí la contraseña',
                prefixIcon: Icon(Icons.lock_outline_rounded),
              ),
              validator: (v) => v != _password.text ? 'Las contraseñas no coinciden.' : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: DeunaSpace.md),
              Text(
                _error!,
                style: TextStyle(color: scheme.error, fontWeight: FontWeight.w600),
              ),
              TextButton(
                onPressed: () => context.go(AppRoutes.forgotPassword),
                child: const Text('Pedir un enlace nuevo'),
              ),
            ],
            const SizedBox(height: DeunaSpace.xl),
            FilledButton(onPressed: _busy ? null : _submit, child: const Text('Guardar y entrar')),
          ],
        ),
      ),
    );
  }
}

/// Abre el enlace de verificación del correo.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, required this.token});

  final String? token;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  late final Future<void> _result = _verify();

  Future<void> _verify() async {
    final token = widget.token;
    if (token == null || token.isEmpty) {
      throw const ApiError(code: 'INVALID_TOKEN', message: 'El enlace está incompleto.');
    }
    await ref.read(sessionProvider.notifier).verifyEmail(token);
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(currentUserProvider) != null;
    return FutureBuilder<void>(
      future: _result,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(body: LoadingView(message: 'Confirmando tu correo…'));
        }
        if (snapshot.hasError) {
          return AuthLayout(
            title: 'No pudimos confirmar tu correo',
            subtitle: ApiError.from(snapshot.error!).message,
            child: signedIn
                ? const ResendVerificationButton()
                : FilledButton(
                    onPressed: () => context.go(AppRoutes.login),
                    child: const Text('Iniciar sesión para pedir otro'),
                  ),
          );
        }
        return AuthLayout(
          title: '¡Correo confirmado!',
          subtitle: 'Ya podés reservar en DEUNA.',
          child: FilledButton(
            onPressed: () => context.go(signedIn ? AppRoutes.explore : AppRoutes.login),
            child: Text(signedIn ? 'Buscar barberías' : 'Iniciar sesión'),
          ),
        );
      },
    );
  }
}

class ResendVerificationButton extends ConsumerStatefulWidget {
  const ResendVerificationButton({super.key, this.compact = false});

  final bool compact;

  @override
  ConsumerState<ResendVerificationButton> createState() => _ResendVerificationButtonState();
}

class _ResendVerificationButtonState extends ConsumerState<ResendVerificationButton> {
  bool _busy = false;
  bool _sent = false;

  Future<void> _resend() async {
    setState(() => _busy = true);
    try {
      await ref.read(deunaApiProvider).resendVerification();
      if (mounted) {
        setState(() => _sent = true);
        showSnack(context, 'Te enviamos otro enlace. Revisá también la carpeta de spam.');
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = Text(_sent ? 'Enlace enviado' : 'Reenviar enlace');
    final onPressed = _busy || _sent ? null : _resend;
    return widget.compact
        ? TextButton(onPressed: onPressed, child: label)
        : FilledButton(onPressed: onPressed, child: label);
  }
}

/// Aviso para quien todavía no confirmó su correo (sin confirmar no puede reservar en producción).
class VerifyEmailBanner extends ConsumerWidget {
  const VerifyEmailBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null || user.emailVerified) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(DeunaRadius.sm),
      ),
      child: Row(
        children: [
          Icon(Icons.mark_email_unread_outlined, size: 20, color: scheme.onPrimaryContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Confirmá tu correo (${user.email}) para poder reservar.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onPrimaryContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const ResendVerificationButton(compact: true),
        ],
      ),
    );
  }
}
