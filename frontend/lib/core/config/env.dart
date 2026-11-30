/// Configuración por entorno, inyectada en tiempo de compilación.
///
/// Nunca se guardan secretos aquí: lo que llega al cliente es público.
/// Ejemplo: `flutter run --dart-define=DEUNA_API_URL=https://api.deuna.cr`
abstract final class Env {
  static const apiBaseUrl = String.fromEnvironment(
    'DEUNA_API_URL',
    defaultValue: 'http://localhost:8080',
  );

  static const country = 'CR';
  static const currency = 'CRC';
  static const timeZone = 'America/Costa_Rica';
}
