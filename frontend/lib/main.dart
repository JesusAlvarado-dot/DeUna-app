import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    // Sin reintentos automáticos: los errores se muestran con un botón "Reintentar".
    ProviderScope(retry: (_, _) => null, child: const DeunaApp()),
  );
}
