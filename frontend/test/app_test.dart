import 'package:deuna/app/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  testWidgets('sin sesión, la app abre en la bienvenida en español', (tester) async {
    await tester.pumpWidget(
      ProviderScope(overrides: testOverrides(FakeDeunaApi()), child: const DeunaApp()),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Tu barbería'), findsOneWidget);
    expect(find.text('Buscar barberías cerca'), findsOneWidget);

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.locale, const Locale('es', 'CR'));
  });

  testWidgets('desde la bienvenida se llega al formulario de acceso', (tester) async {
    await tester.pumpWidget(
      ProviderScope(overrides: testOverrides(FakeDeunaApi()), child: const DeunaApp()),
    );
    await tester.pumpAndSettle();

    // En pantallas bajas la bienvenida se desplaza: primero se lleva el botón a la vista.
    await tester.ensureVisible(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();

    expect(find.text('Hola de nuevo'), findsOneWidget);
    // La API falsa está en modo demo: se ofrecen las cuentas ficticias.
    expect(find.text('Cuentas de demostración'), findsOneWidget);

    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    expect(find.text('Escribí un correo válido.'), findsOneWidget);
  });
}
