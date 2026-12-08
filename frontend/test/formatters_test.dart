import 'package:deuna/core/format/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatColones', () {
    test('usa punto de miles y el símbolo ₡', () {
      expect(formatColones(4000), '₡4.000');
      expect(formatColones(320), '₡320');
      expect(formatColones(1250000), '₡1.250.000');
      expect(formatColones(0), '₡0');
    });
  });

  group('horas', () {
    test('minutos desde la medianoche en formato de 12 horas', () {
      expect(formatMinuteOfDay(9 * 60), '9:00 a. m.');
      expect(formatMinuteOfDay(12 * 60 + 30), '12:30 p. m.');
      expect(formatMinuteOfDay(19 * 60), '7:00 p. m.');
      expect(formatMinuteOfDay(0), '12:00 a. m.');
    });

    test('un instante UTC se muestra en hora de Costa Rica (UTC−6)', () {
      final instant = DateTime.utc(2030, 1, 7, 15, 0); // 9:00 en Costa Rica
      expect(formatTime(instant), '9:00 a. m.');
      expect(toCostaRica(DateTime.utc(2030, 1, 8, 3, 0)).day, 7); // 21:00 del día anterior
    });
  });

  group('fechas', () {
    test('fecha larga y corta en español', () {
      final monday = DateTime(2030, 1, 7);
      expect(formatLongDate(monday), 'lunes 7 de enero');
      expect(formatShortDate(monday), 'lun 7 ene');
      expect(isoDate(monday), '2030-01-07');
    });
  });

  test('distancias, duraciones, calificaciones e iniciales', () {
    expect(formatDistance(0.45), '450 m');
    expect(formatDistance(1.5), '1,5 km');
    expect(formatDistance(18.7), '19 km');
    expect(formatDuration(45), '45 min');
    expect(formatDuration(90), '1 h 30 min');
    expect(formatRating(4.4), '4,4');
    expect(formatRating(null), 'Nuevo');
    expect(initials('Kevin Mora'), 'KM');
    expect(initials('Andrea'), 'A');
    expect(initials('Esmalte & Co.'), 'EC');
  });
}
