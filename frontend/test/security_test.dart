import 'package:deuna/core/theme/app_theme.dart';
import 'package:deuna/features/admin/admin_security_screen.dart';
import 'package:deuna/features/auth/presentation/account_security.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

Widget _host(FakeDeunaApi api, Widget child) => ProviderScope(
  overrides: testOverrides(api),
  child: MaterialApp(theme: AppTheme.light(), home: child),
);

void main() {
  testWidgets('el panel de seguridad muestra IPs bloqueadas y eventos', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = FakeDeunaApi();

    await tester.pumpWidget(_host(api, const AdminSecurityScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Defensa activa'), findsOneWidget);
    expect(find.text('IPs bloqueadas (1)'), findsOneWidget);
    expect(find.text('203.0.113.7'), findsOneWidget);
    expect(find.text('Crítico'), findsOneWidget);
    expect(find.textContaining('GET /.env'), findsOneWidget);

    await tester.tap(find.text('Desbloquear'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('unblock:203.0.113.7'));
  });

  testWidgets('cambiar la contraseña pide la actual y avisa si está mal', (tester) async {
    final api = FakeDeunaApi();
    await tester.pumpWidget(
      _host(
        api,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showChangePasswordDialog(context),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'otra-clave-9');
    await tester.enterText(fields.at(1), 'mi-clave-nueva-1');
    await tester.enterText(fields.at(2), 'no-coincide-1');
    await tester.tap(find.text('Cambiar'));
    await tester.pumpAndSettle();
    expect(find.text('No coincide con la nueva.'), findsOneWidget);
    expect(api.calls, isNot(contains('changePassword')));

    await tester.enterText(fields.at(2), 'mi-clave-nueva-1');
    await tester.tap(find.text('Cambiar'));
    await tester.pumpAndSettle();
    expect(find.text('La contraseña actual no es correcta.'), findsOneWidget);

    await tester.enterText(fields.at(0), 'clave-actual-1');
    await tester.tap(find.text('Cambiar'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining('Cambiamos tu contraseña'), findsOneWidget);
  });
}
