# CLAUDE.md — DEUNA

## Qué es
Marketplace costarricense de servicios con reserva de citas (barberías y salones de uñas).
Español, Costa Rica, CRC, `America/Costa_Rica`. Plan por fases en `docs/fases.md`.

## Estructura
- `/frontend` — Flutter (web, Android, iOS). Riverpod 3 + go_router + dio. Feature-first:
  `lib/features/<feature>/{application,presentation}`; API, modelos, tema y componentes en `lib/core`.
  Todo endpoint nuevo va en `core/network/deuna_api.dart` y su modelo en `core/models/models.dart`.
- `/backend` — Spring Boot 4.1, Java 21, Maven wrapper (`mvnw`, no hay Maven global).
  Un paquete por módulo de negocio bajo `cr.deuna.api.<modulo>` (entidades, repositorios, servicio,
  controlador). Los controladores solo traducen HTTP; las reglas viven en servicios y entidades.
  Si un módulo crece, se parte en subpaquetes `api`/`application`/`domain`/`infrastructure`.
- `/docs` — arquitectura, ADRs (`docs/adr`), guías.

## Comandos
- Backend: `cd backend; .\mvnw.cmd test` (integración con PostgreSQL embebido, sin Docker); demo: `.\mvnw.cmd spring-boot:run "-Dspring-boot.run.profiles=demo"`.
- Todo junto: `.\scripts\demo.ps1`.
- Frontend: `cd frontend; flutter analyze; flutter test; flutter run -d chrome`.
- Base local: `backend/db/setup-local.sql` (ver `docs/base-de-datos.md`).
- Producción: `deploy/` (Docker Compose + Caddy), guía en `docs/despliegue.md`; artefacto con `.\mvnw.cmd -Pprod package` (sin PostgreSQL embebido).
- Íconos: `dart run flutter_launcher_icons` desde `frontend/` (fuente en `assets/branding/`).

## Reglas
- Nunca credenciales ni API keys en el repo: variables de entorno + `*.example`. `DEUNA_DB_PASSWORD` no tiene valor por defecto a propósito.
- Esquema solo por migraciones Flyway (`backend/src/main/resources/db/migration`, `V<n>__descripcion.sql`); `ddl-auto=validate`.
- Dinero: enteros en colones (`long` / `BIGINT`), nunca `double`/`float`; ver ADR-003.
- Tiempo: inyectar `Clock` (`TimeConfig`), nunca `LocalDateTime.now()`. Se guarda en UTC (`timestamptz`), se muestra en hora de Costa Rica.
- Geografía: hoy Haversine en SQL sobre latitud/longitud; PostGIS pendiente (ADR-002). Las búsquedas por cercanía van en SQL, no en memoria.
- Reservas: retención `HELD` de `deuna.booking.hold-minutes` (10); anti-doble-reserva = restricción de exclusión `bookings_no_overlap` en PostgreSQL. Inyectar `Clock` para todo "ahora".
- Datos de demostración solo en `DemoDataSeeder` (perfil demo), nunca en migraciones ni dentro de la app.
- Legal: textos en `frontend/lib/features/legal/legal_texts.dart`. Al cambiarlos, subir la versión
  ahí y en `backend/.../legal/LegalVersions.java`. Los textos deben describir lo que el sistema hace
  de verdad (p. ej. qué se borra al eliminar la cuenta). Titular legal solo por variables de entorno,
  nunca datos inventados. Ver `docs/legal/README.md`.
- Seguridad: API sin estado, JWT, roles `CUSTOMER`, `BUSINESS_OWNER`, `STAFF`, `ADMIN`. La autorización real vive en el servidor; un negocio solo ve lo suyo.
- Defensa activa (`cr.deuna.api.defense`, ver `docs/seguridad.md`): todo JWT lleva `sv` (versión de sesión) y se valida contra la base; lo que cambie credenciales o rol debe llamar `User.revokeSessions()`. Nuevas contraseñas pasan por `PasswordPolicy`. Ninguna ruta real puede empezar como una ruta trampa (`TrapFilter.BAIT_PREFIXES` y `@trampas` del Caddyfile). Un servicio externo nuevo en la app web exige sumarlo a la CSP del Caddyfile. La API nunca publica puertos (la IP del cliente depende de Caddy).
- Comisión y promoción: ver `docs/negocio.md`. Los límites viven en `promotions` / `platform_settings` (editables en /admin), nunca constantes en el código. La comisión se fija al completar (`CommissionService`) y no se recalcula.
- Correo por `EmailOutbox` (sale después del commit) y avisos por `NotificationService`; proveedores detrás de `EmailSender` (Brevo/log) e `ImageStorage` (Cloudinary/local).
- Roles en la app: cada uno tiene su shell (`CustomerShell`, `OwnerShell`, `AdminShell`) y `_homeFor` en `router.dart` decide el inicio.
- Categorías: cada `ServiceKind` pertenece a una categoría (`barberia`, `unas`; `OTRO` a todas) y un
  negocio solo usa los tipos de la suya (`KIND_NOT_IN_CATEGORY`). Activar una categoría nueva =
  migración que la activa y amplía `services_kind_check` + kit en `DemoDataSeeder` + `CategoryTerms`
  en `frontend/lib/core/models/category_terms.dart`. En la interfaz, las palabras que dependen del
  negocio (barbero/manicurista, barbería/salón) salen de `terms`, nunca escritas a mano.
- No simular integraciones: lo que no existe se marca como pendiente en `docs/fases.md`.
- Mobile-first y responsive (móvil, tablet, escritorio). Textos de interfaz en español.
- Código y comentarios en español; identificadores en inglés. Commits convencionales.
