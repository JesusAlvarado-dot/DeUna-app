import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'app/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Web: direcciones sin "#" (/privacidad, /verificar?token=...). Así funcionan los enlaces de los
  // correos y las páginas legales que piden Google Play y la App Store. Caddy devuelve index.html
  // para cualquier ruta. En Android e iOS no hace nada.
  usePathUrlStrategy();
  runApp(
    // Sin reintentos automáticos: los errores se muestran con un botón "Reintentar".
    ProviderScope(retry: (_, _) => null, child: const DeunaApp()),
  );
}
