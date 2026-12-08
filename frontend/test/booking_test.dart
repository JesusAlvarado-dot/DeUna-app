import 'package:deuna/core/theme/app_theme.dart';
import 'package:deuna/features/booking/presentation/booking_flow_screen.dart';
import 'package:deuna/features/booking/presentation/checkout_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

Widget _host(FakeDeunaApi api, Widget child) => ProviderScope(
  overrides: testOverrides(api),
  child: MaterialApp(theme: AppTheme.light(), home: child),
);

void main() {
  testWidgets('el flujo muestra servicios, barberos (con "sin preferencia") y horas', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = FakeDeunaApi();

    await tester.pumpWidget(
      _host(api, const BookingFlowScreen(businessId: 'b1', initialServiceId: 's2')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Corte clásico'), findsOneWidget);
    expect(find.text('₡6.500'), findsWidgets);
    expect(find.text('Sin preferencia'), findsOneWidget);
    expect(find.text('Kevin Mora'), findsOneWidget);
    // Servicio preseleccionado desde la ficha y sin barbero preferido.
    expect(api.calls.last, 'availability:s2:any');

    // Sin hora elegida no se puede apartar.
    final button = find.widgetWithText(FilledButton, 'Elegí una hora');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);

    // Elegir barbero vuelve a pedir la disponibilidad solo para él.
    await tester.tap(find.text('Kevin Mora'));
    await tester.pumpAndSettle();
    expect(api.calls.last, 'availability:s2:k1');

    await tester.tap(find.text('9:00 a. m.'));
    await tester.pumpAndSettle();
    expect(find.text('Apartar este espacio · 10 min'), findsOneWidget);
  });

  testWidgets('la retención muestra la cuenta regresiva y se confirma', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = FakeDeunaApi()..now = DateTime.now().toUtc();

    await tester.pumpWidget(_host(api, const CheckoutScreen(bookingId: 'r1')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    expect(find.text('Tu espacio está apartado'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^(10:00|09:5\d)$')), findsOneWidget);
    expect(find.text('Barbería de Prueba'), findsOneWidget);
    expect(find.text('₡4.000'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Fade bajo');
    await tester.tap(find.text('Confirmar reserva'));
    await tester.pumpAndSettle();

    expect(api.calls, contains('confirm:r1:Fade bajo'));
    expect(find.text('Barbería de Prueba ya tiene tu solicitud'), findsOneWidget);
    expect(find.text('Ver mis reservas'), findsOneWidget);

    // Desmontar para cancelar el temporizador.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('si la retención ya venció, ofrece elegir otro horario', (tester) async {
    final api = FakeDeunaApi()..holdLeft = const Duration(seconds: -5);

    await tester.pumpWidget(_host(api, const CheckoutScreen(bookingId: 'r1')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    expect(find.text('Se acabó el tiempo'), findsOneWidget);
    expect(find.text('Elegir otro horario'), findsOneWidget);
    expect(find.text('Confirmar reserva'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
