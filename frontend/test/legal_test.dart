import 'package:deuna/app/app.dart';
import 'package:deuna/core/data/providers.dart';
import 'package:deuna/core/models/models.dart';
import 'package:deuna/features/legal/legal_screen.dart';
import 'package:deuna/features/owner/presentation/owner_dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  testWidgets('desde la bienvenida se llega a todo lo legal sin sesión', (tester) async {
    await tester.pumpWidget(
      ProviderScope(overrides: testOverrides(FakeDeunaApi()), child: const DeunaApp()),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Legal'));
    await tester.tap(find.text('Legal'));
    await tester.pumpAndSettle();

    expect(find.text('Legal y privacidad'), findsOneWidget);
    for (final doc in LegalDocument.values) {
      expect(find.text(doc.title), findsOneWidget);
    }
    // Sin datos del titular en el servidor: se muestra pendiente, nunca datos inventados.
    expect(find.textContaining(LegalHolderCard.pending), findsWidgets);

    await tester.tap(find.text(LegalDocument.privacy.title));
    await tester.pumpAndSettle();
    expect(find.text('1. Responsable'), findsOneWidget);
  });

  testWidgets('el titular configurado en el servidor aparece en los textos', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testOverrides(FakeDeunaApi()),
          appInfoProvider.overrideWith(
            (ref) async => const AppInfo(
              demoMode: false,
              holdMinutes: 10,
              maxDaysAhead: 30,
              legal: LegalInfo(
                holderName: 'Titular de Prueba S.A.',
                holderId: '3-101-000000',
                address: 'San José',
                contactEmail: 'privacidad@prueba.cr',
              ),
            ),
          ),
        ],
        child: const MaterialApp(home: LegalScreen(document: LegalDocument.terms)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Titular de Prueba S.A.'), findsOneWidget);
    expect(find.textContaining('privacidad@prueba.cr'), findsOneWidget);
    expect(find.textContaining(LegalHolderCard.pending), findsNothing);
  });

  testWidgets('el dueño acepta los Términos para establecimientos', (tester) async {
    final api = FakeDeunaApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: testOverrides(api),
        child: const MaterialApp(home: Scaffold(body: BusinessTermsBanner())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Los acepto'));
    await tester.pumpAndSettle();

    expect(api.calls, contains('acceptBusinessTerms'));
    expect(find.textContaining('aceptaste los Términos'), findsOneWidget);
  });
}
