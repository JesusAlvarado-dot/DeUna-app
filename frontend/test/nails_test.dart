import 'package:deuna/core/models/models.dart';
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
  test('cada categoría solo ofrece sus propios tipos de servicio', () {
    for (final terms in CategoryTerms.active) {
      for (final kind in terms.kinds) {
        expect(
          kind.categorySlug == null || kind.categorySlug == terms.slug,
          isTrue,
          reason: '${kind.name} no es de ${terms.slug}',
        );
      }
      expect(terms.quickKinds, isNotEmpty);
      expect(terms.quickKinds.every(terms.kinds.contains), isTrue);
    }
    expect(CategoryTerms.unas.kinds, contains(ServiceKind.pedicura));
    expect(CategoryTerms.unas.kinds, isNot(contains(ServiceKind.fade)));
    expect(ServiceKind.parse('SEMIPERMANENTE'), ServiceKind.semipermanente);
  });

  test('las palabras concuerdan con la categoría', () {
    expect(CategoryTerms.of('unas').staff, 'manicurista');
    expect(CategoryTerms.of('barberia').allPlaces, 'todas las barberías');
    expect(CategoryTerms.of('unas').allPlaces, 'todos los salones de uñas');
    expect(CategoryTerms.of('barberia').agree('registrad'), 'registrada');
    expect(CategoryTerms.of('unas').agree('registrad'), 'registrado');
    // Una categoría desconocida (o una respuesta vieja de la API) usa términos generales.
    expect(CategoryTerms.of('spa').staff, 'profesional');
  });

  testWidgets('en un salón de uñas se elige manicurista', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = FakeDeunaApi()..categorySlug = 'unas';

    await tester.pumpWidget(_host(api, const BookingFlowScreen(businessId: 'b1')));
    await tester.pumpAndSettle();

    expect(find.text('Elegí a tu manicurista'), findsOneWidget);
    expect(find.textContaining('barbero'), findsNothing);
  });

  testWidgets('la reserva en un salón habla de manicurista y de uñas', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 1600 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = FakeDeunaApi()..categorySlug = 'unas';

    await tester.pumpWidget(_host(api, const CheckoutScreen(bookingId: 'r1')));
    await tester.pump();

    expect(find.text('Nota para tu manicurista (opcional)'), findsOneWidget);
    expect(find.text('Manicurista'), findsOneWidget);
    expect(find.textContaining('barbería'), findsNothing);
  });
}
