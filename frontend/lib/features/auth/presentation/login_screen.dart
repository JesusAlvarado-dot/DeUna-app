import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/data/providers.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/tokens.dart';
import '../application/session_controller.dart';
import 'auth_layout.dart';

/// Cierra la pantalla de acceso si se abrió encima de otra con `push`.
///
/// La redirección del router no alcanza a las rutas apiladas, así que sin esto el acceso
/// quedaba abierto después de entrar. Con `from` (la pantalla que pidió sesión) se reemplaza
/// el acceso por ella; sin `from` se vuelve a la pantalla de abajo.
void closeAuthIfPushed(BuildContext context, String? from) {
  final route = ModalRoute.of(context);
  if (!(route?.isCurrent ?? false) || !context.canPop()) return;
  if (from != null && from.startsWith('/')) {
    context.pushReplacement(from);
  } else {
    context.pop();
  }
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.from});

  final String? from;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).login(_email.text.trim(), _password.text);
      // Con el acceso abierto encima de otra pantalla (push), se cierra y se vuelve a ella;
      // si no, el router redirige solo (a `from` o al inicio según el rol).
      if (mounted) closeAuthIfPushed(context, widget.from);
    } catch (e) {
      if (mounted) setState(() => _error = ApiError.from(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _fillDemo(String email) {
    _email.text = email;
    _password.text = 'DeunaDemo2026';
  }

  @override
  Widget build(BuildContext context) {
    final demo = ref.watch(appInfoProvider).value?.demoMode ?? false;
    final scheme = Theme.of(context).colorScheme;
    return AuthLayout(
      title: 'Hola de nuevo',
      subtitle: 'Iniciá sesión para reservar y ver tus citas.',
      child: Form(
        key: _form,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Correo',
                  prefixIcon: Icon(Icons.mail_outline_rounded),
                ),
                validator: (v) =>
                    (v == null || !v.contains('@')) ? 'Escribí un correo válido.' : null,
              ),
              const SizedBox(height: DeunaSpace.md),
              TextFormField(
                controller: _password,
                obscureText: _obscure,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Contraseña',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Mostrar contraseña' : 'Ocultar contraseña',
                    icon: Icon(
                      _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (v) => (v == null || v.isEmpty) ? 'Escribí tu contraseña.' : null,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => context.push(AppRoutes.forgotPassword),
                  child: const Text('¿Olvidaste tu contraseña?'),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: DeunaSpace.md),
                Text(
                  _error!,
                  style: TextStyle(color: scheme.error, fontWeight: FontWeight.w600),
                ),
              ],
              const SizedBox(height: DeunaSpace.xl),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                      )
                    : const Text('Entrar'),
              ),
              const SizedBox(height: DeunaSpace.md),
              TextButton(
                onPressed: () => context.pushReplacement(
                  Uri(path: AppRoutes.register, queryParameters: {'from': ?widget.from}).toString(),
                ),
                child: const Text('¿No tenés cuenta? Creala gratis'),
              ),
              if (demo) ...[
                const SizedBox(height: DeunaSpace.xl),
                _DemoAccounts(onPick: _fillDemo),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Atajos para las cuentas ficticias (solo cuando la API corre en modo demostración).
class _DemoAccounts extends StatelessWidget {
  const _DemoAccounts({required this.onPick});

  final void Function(String email) onPick;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(DeunaSpace.lg),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(DeunaRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Cuentas de demostración', style: text.titleSmall),
          const SizedBox(height: 4),
          Text('Datos ficticios. Tocá una para llenar el formulario.', style: text.bodySmall),
          const SizedBox(height: DeunaSpace.md),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.person_outline, size: 18),
                label: const Text('Cliente'),
                onPressed: () => onPick('cliente@demo.deuna.cr'),
              ),
              ActionChip(
                avatar: const Icon(Icons.storefront_outlined, size: 18),
                label: const Text('Barbería · La Esquina'),
                onPressed: () => onPick('dueno.la-esquina@demo.deuna.cr'),
              ),
              ActionChip(
                avatar: const Icon(Icons.back_hand_outlined, size: 18),
                label: const Text('Uñas · Esmalte & Co.'),
                onPressed: () => onPick('dueno.esmalte-co@demo.deuna.cr'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
