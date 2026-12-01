import 'package:deuna/core/theme/app_theme.dart';
import 'package:deuna/features/auth/presentation/register_screen.dart';
import 'package:deuna/features/booking/presentation/booking_flow_screen.dart';
import 'package:deuna/features/explore/presentation/quick_slots_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/fakes.dart';

Widget _host(FakeDeunaApi api, Widget child) => ProviderScope(
  overrides: testOverrides(api),
  child: MaterialApp.router(
    theme: AppTheme.light(),
    routerConfig: GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => child),
        GoRoute(
          path: '/acceso',
          builder: (_, _) => const Scaffold(body: Text('PANTALLA DE ACCESO')),
        ),
      ],
    ),
  ),
);

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('"De una" muestra el primer espacio y cambia por tipo de servicio', (tester) async {
    _phone(tester);
    final api = FakeDeunaApi()..now = DateTime.now().toUtc();

    await tester.pumpWidget(_host(api, const QuickSlotsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Lo más pronto, cerca de vos'), findsOneWidget);
    expect(find.text('Barbería de Prueba'), findsOneWidget);
    expect(find.text('Apartar'), findsOneWidget);
    expect(api.calls, contains('quick:CORTE'));

    await tester.tap(find.text('Barba'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('quick:BARBA'));
    expect(find.text('Nada libre por ahora'), findsOneWidget);
  });

  testWidgets('día lleno: ofrece la lista de espera y pide iniciar sesión', (tester) async {
    _phone(tester);
    final api = FakeDeunaApi()..fullDay = true;

    await tester.pumpWidget(_host(api, const BookingFlowScreen(businessId: 'b1')));
    await tester.pumpAndSettle();

    final button = find.text('Avisarme si se libera');
    await tester.ensureVisible(button);
    expect(button, findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();
    // Sin sesión no se anota: primero hay que entrar.
    expect(find.text('PANTALLA DE ACCESO'), findsOneWidget);
    expect(api.calls.where((c) => c.startsWith('waitlist')), isEmpty);
  });

  testWidgets('el registro exige aceptar términos y privacidad', (tester) async {
    _phone(tester);
    final api = FakeDeunaApi();

    await tester.pumpWidget(_host(api, const RegisterScreen()));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Nombre completo'), 'Ana Solís');
    await tester.enterText(find.widgetWithText(TextFormField, 'Correo'), 'ana@prueba.cr');
    await tester.enterText(find.widgetWithText(TextFormField, 'Contraseña'), 'clave-segura-1');
    await tester.tap(find.text('Crear cuenta'));
    await tester.pumpAndSettle();

    expect(
      find.text('Para crear la cuenta tenés que aceptar los términos y la política de privacidad.'),
      findsOneWidget,
    );
    expect(find.text('Ver términos'), findsOneWidget);
    expect(find.text('Ver privacidad'), findsOneWidget);
  });
}
