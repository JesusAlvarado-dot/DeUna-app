import 'package:deuna/core/models/models.dart';
import 'package:deuna/core/network/api_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  test('la ficha de un negocio se lee completa', () {
    final b = BusinessDetail.fromJson(businessJson());

    expect(b.services.first.priceCrc, 4000);
    expect(b.staff.first.ratingAverage, 4.8);
    expect(b.staff.last.ratingAverage, isNull);
    expect(b.photos.single.url, isNull);
    expect(b.hoursFor(1)?.openMinute, 540);
    expect(b.fullAddress, 'Calle 1, Escalante, San José');
  });

  test('una reserva retenida trae su vencimiento y la hora del servidor', () {
    final now = DateTime.utc(2030, 1, 7, 14);
    final booking = Booking.fromJson(
      bookingJson(
        status: 'HELD',
        serverTime: now,
        holdExpiresAt: now.add(const Duration(minutes: 10)),
      ),
    );

    expect(booking.status, BookingStatus.held);
    expect(booking.status.label, 'Apartada');
    expect(booking.status.isUpcoming, isTrue);
    expect(booking.holdExpiresAt!.difference(booking.serverTime), const Duration(minutes: 10));
  });

  test('los estados desconocidos no rompen la app', () {
    final now = DateTime.utc(2030);
    final booking = Booking.fromJson(bookingJson(status: 'ALGO_NUEVO', serverTime: now));
    expect(booking.status, BookingStatus.expired);
  });

  test('los errores de la API se traducen con su código', () {
    final error = ApiError.from(
      DioException(
        requestOptions: RequestOptions(path: '/x'),
        response: Response(
          requestOptions: RequestOptions(path: '/x'),
          statusCode: 409,
          data: {'code': 'SLOT_TAKEN', 'detail': 'Ese espacio acaba de ser tomado.'},
        ),
      ),
    );
    expect(error.code, 'SLOT_TAKEN');
    expect(error.message, 'Ese espacio acaba de ser tomado.');

    final offline = ApiError.from(
      DioException(
        requestOptions: RequestOptions(path: '/x'),
        type: DioExceptionType.connectionError,
      ),
    );
    expect(offline.code, 'NETWORK');
  });
}
