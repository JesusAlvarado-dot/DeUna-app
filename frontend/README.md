# DEUNA · app Flutter

App de DEUNA para web, Android e iOS. Ver el [README principal](../README.md).

```powershell
flutter run -d chrome --web-port 5173            # API en http://localhost:8080
flutter run --dart-define=DEUNA_API_URL=http://10.0.2.2:8080   # emulador Android
flutter analyze
flutter test
```

Estructura (`lib/`):

- `app/` — tema, rutas (go_router) y navegación adaptable.
- `core/` — sistema de diseño (`theme/`), componentes (`widgets/`), red (`network/`), modelos,
  formatos de Costa Rica (`format/`), ubicación y mapa.
- `features/<funcionalidad>/{application,presentation}` — explorar, negocio, reservas,
  favoritos, perfil, acceso y panel del negocio (`owner/`).

Tipografía: Plus Jakarta Sans (licencia OFL, `assets/fonts/OFL.txt`).
