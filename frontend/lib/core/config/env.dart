import 'package:flutter/foundation.dart';

/// Configuración por entorno, inyectada en tiempo de compilación.
///
/// Nunca se guardan secretos aquí: lo que llega al cliente es público.
abstract final class Env {
  static const _apiOverride = String.fromEnvironment('DEUNA_API_URL');

  /// URL de la API:
  /// - Si se compila con `--dart-define=DEUNA_API_URL=...`, esa (obligatorio para Android/iOS
  ///   de producción, p. ej. https://deuna.cr).
  /// - Web en producción: el mismo dominio desde el que se sirve la app (Caddy enruta /api).
  /// - Desarrollo: http://localhost:8080.
  static String get apiBaseUrl {
    if (_apiOverride.isNotEmpty) return _apiOverride;
    if (kIsWeb && kReleaseMode) return Uri.base.origin;
    return 'http://localhost:8080';
  }

  static const country = 'CR';
  static const currency = 'CRC';
  static const timeZone = 'America/Costa_Rica';
  static const supportEmail = String.fromEnvironment(
    'DEUNA_SUPPORT_EMAIL',
    defaultValue: 'hola@deuna.cr',
  );
}
