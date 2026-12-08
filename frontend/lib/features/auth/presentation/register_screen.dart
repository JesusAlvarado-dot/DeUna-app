import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/tokens.dart';
import '../application/session_controller.dart';
import 'auth_layout.dart';
import 'login_screen.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key, this.from});

  final String? from;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  bool _accepted = false;
  ApiError? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (!_accepted) {
      setState(
        () => _error = const ApiError(
          code: 'TERMS',
          message:
              'Para crear la cuenta tenés que aceptar los términos y la política de privacidad.',
        ),
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .register(
            email: _email.text.trim(),
            password: _password.text,
            fullName: _name.text.trim(),
            phone: _phone.text.trim(),
          );
      if (mounted) closeAuthIfPushed(context, widget.from);
    } catch (e) {
      if (mounted) setState(() => _error = ApiError.from(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fields = _error?.fields ?? const {};
    return AuthLayout(
      title: 'Creá tu cuenta',
      subtitle: 'Es gratis. Solo la usamos para tus reservas.',
      child: Form(
        key: _form,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Nombre completo',
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                  errorText: fields['fullName'],
                ),
                validator: (v) => (v == null || v.trim().length < 2) ? 'Escribí tu nombre.' : null,
              ),
              const SizedBox(height: DeunaSpace.md),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Correo',
                  prefixIcon: const Icon(Icons.mail_outline_rounded),
                  errorText: fields['email'],
                ),
                validator: (v) =>
                    (v == null || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim()))
                    ? 'Escribí un correo válido.'
                    : null,
              ),
              const SizedBox(height: DeunaSpace.md),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Teléfono (opcional)',
                  hintText: '8888-8888',
                  prefixIcon: const Icon(Icons.phone_outlined),
                  helperText: 'Para que el negocio pueda avisarte de cambios.',
                  errorText: fields['phone'],
                ),
                validator: (v) =>
                    (v != null && v.isNotEmpty && !RegExp(r'^[0-9 +()-]+$').hasMatch(v))
                    ? 'Solo números.'
                    : null,
              ),
              const SizedBox(height: DeunaSpace.md),
              TextFormField(
                controller: _password,
                obscureText: _obscure,
                autofillHints: const [AutofillHints.newPassword],
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Contraseña',
                  helperText: 'Mínimo 8 caracteres.',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  errorText: fields['password'],
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Mostrar contraseña' : 'Ocultar contraseña',
                    icon: Icon(
                      _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (v) => (v == null || v.length < 8) ? 'Mínimo 8 caracteres.' : null,
              ),
              const SizedBox(height: DeunaSpace.sm),
              CheckboxListTile(
                value: _accepted,
                onChanged: (v) => setState(() => _accepted = v ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text(
                  'Soy mayor de 18 años y acepto los términos, la política de privacidad y las '
                  'normas de la comunidad',
                ),
                subtitle: Wrap(
                  spacing: 4,
                  children: [
                    TextButton(
                      onPressed: () => context.push(AppRoutes.terms),
                      child: const Text('Ver términos'),
                    ),
                    TextButton(
                      onPressed: () => context.push(AppRoutes.privacy),
                      child: const Text('Ver privacidad'),
                    ),
                    TextButton(
                      onPressed: () => context.push(AppRoutes.community),
                      child: const Text('Ver normas'),
                    ),
                  ],
                ),
              ),
              if (_error != null && fields.isEmpty) ...[
                const SizedBox(height: DeunaSpace.md),
                Text(
                  _error!.message,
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
                    : const Text('Crear cuenta'),
              ),
              const SizedBox(height: DeunaSpace.md),
              TextButton(
                onPressed: () => context.pushReplacement(
                  Uri(path: AppRoutes.login, queryParameters: {'from': ?widget.from}).toString(),
                ),
                child: const Text('Ya tengo cuenta'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
