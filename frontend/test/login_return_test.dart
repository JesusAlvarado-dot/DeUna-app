import 'package:deuna/core/theme/app_theme.dart';
import 'package:deuna/features/auth/presentation/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/fakes.dart';

/// Pantalla de inicio que abre el acceso encima con `push` (como «Reservar» sin sesión).
GoRouter _router(String loginLocation) => GoRouter(
  routes: [
    GoRoute(
      path: '/',
      builder: (context, _) => Scaffold(
        body: Column(
          children: [
            const Text('Ficha del negocio'),
            TextButton(onPressed: () => context.push(loginLocation), child: const Text('Reservar')),
          ],
        ),
      ),
    ),
    GoRoute(
      path: '/acceso',
      builder: (_, state) => LoginScreen(from: state.uri.queryParameters['from']),
    ),
    GoRoute(
      path: '/reservar',
      builder: (_, _) => const Scaffold(body: Text('Elegí el horario')),
    ),
  ],
);

Future<void> _signIn(WidgetTester tester, String loginLocation) async {
  tester.view.physicalSize = const Size(390 * 3, 1000 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: testOverrides(FakeLoginApi()),
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: _router(loginLocation)),
    ),
  );
  await tester.tap(find.text('Reservar'));
  await tester.pumpAndSettle();
  expect(find.text('Hola de nuevo'), findsOneWidget);

  await tester.enterText(find.byType(TextFormField).at(0), 'cliente@prueba.cr');
  await tester.enterText(find.byType(TextFormField).at(1), 'clave-de-prueba');
  await tester.tap(find.text('Entrar'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('al entrar se cierra el acceso y se vuelve a la pantalla de antes', (tester) async {
    await _signIn(tester, '/acceso');

    expect(find.text('Hola de nuevo'), findsNothing);
    expect(find.text('Ficha del negocio'), findsOneWidget);
  });

  testWidgets('al entrar con «from» se sigue a la pantalla que pidió la sesión', (tester) async {
    await _signIn(tester, '/acceso?from=%2Freservar');

    expect(find.text('Hola de nuevo'), findsNothing);
    expect(find.text('Elegí el horario'), findsOneWidget);
  });
}
