# Plan por fases y estado

Leyenda: ✅ hecho · 🟡 parcial · ⏳ pendiente · ⚠️ requiere acción del entorno

Última actualización: 2026-11-30.

## Fase 1 — Cimientos ✅

Entorno inspeccionado, monorepo, Flutter (android · ios · web), Spring Boot 4.1 / Java 21 con
Maven wrapper, documentación y ADRs.

## Fase 2 — Sistema de diseño y pantallas ✅

| Tarea | Estado | Nota |
|---|---|---|
| Sistema de diseño | ✅ | `lib/core/theme`: paleta coral/bosque/crema, Plus Jakarta Sans incluida (OFL), radios, espacios, breakpoints |
| Componentes | ✅ | `lib/core/widgets`: logo, portada de negocio, calificación, estado de reserva, vistas de carga/error/vacío |
| Navegación | ✅ | go_router con rutas en español, protección por sesión y rol; barra inferior en móvil y riel lateral desde 840 px |
| Pantallas | ✅ | Bienvenida, acceso, registro, explorar, mapa, ficha, reseñas, reservar, confirmar, mis reservas, favoritos, perfil, panel (5) |
| Datos de demostración | ✅ | Vienen de la API en perfil `demo` (no hay datos inventados dentro de la app) |

## Fase 3 — Autenticación y API ✅

| Tarea | Estado | Nota |
|---|---|---|
| Registro / inicio de sesión | ✅ | BCrypt, JWT HS256 propio (`DEUNA_JWT_SECRET`), respuesta igual si el correo no existe |
| Roles | ✅ | `CUSTOMER`, `BUSINESS_OWNER`, `STAFF`, `ADMIN`; registro público solo crea clientes |
| Modelos y migraciones | ✅ | Flyway V1–V2; Hibernate en `validate` |
| Errores | ✅ | Problem Details (RFC 9457) con `code` estable; la app traduce por código |
| App ↔ API | ✅ | Token en almacenamiento seguro; 401 cierra la sesión |
| Documentación | ✅ | Swagger en `/swagger-ui.html` (29 rutas) |

## Fase 4 — Negocio ✅ (con PostGIS pendiente)

| Tarea | Estado | Nota |
|---|---|---|
| Establecimientos cercanos | ✅ | Haversine en SQL, radio y orden por distancia/calificación/precio. PostGIS pendiente (ADR-002) |
| Servicios y precios | ✅ | Colones enteros; precio copiado en la reserva |
| Personal / barbero preferido | ✅ | O "sin preferencia": se asigna el primero libre |
| Horarios y disponibilidad | ✅ | Espacios cada 30 min, anticipación mínima 30 min, hasta 30 días |
| **Retención de 10 minutos** | ✅ | Estado `HELD` con vencimiento; nadie más ve ni toma el espacio; se libera sola (proceso cada minuto) o al soltarla |
| Anti-doble-reserva | ✅ | 3 capas: disponibilidad, bloqueo por barbero, restricción de exclusión en PostgreSQL |
| Reservas | ✅ | HELD → PENDING → CONFIRMED → COMPLETED; cancelar / rechazar |
| Reseñas verificadas | ✅ | Una por cita completada, solo del cliente de esa cita; nombre público "Andrea S." |
| Favoritos | ✅ | |
| Mapa | ✅ | OpenStreetMap detrás de `DeunaMap` (cambiar a Google Maps = un archivo) |
| Fotos | ⏳ | El modelo existe; subir imágenes requiere el servicio de almacenamiento (pendiente). Se muestran portadas de diseño rotuladas "foto pendiente" |

## Fase 5 — Paneles y comisiones 🟡

| Tarea | Estado | Nota |
|---|---|---|
| Panel del negocio | ✅ | Indicadores, solicitudes, agenda, servicios, equipo, datos, ubicación, horario |
| Ingresos y comisión | 🟡 | Comisión **estimada** al 8 % (configurable en `platform_settings`); sin cobros |
| Panel de administración DEUNA | ⏳ | Aprobar/suspender negocios, categorías, invitar dueños |
| Promoción de lanzamiento | ⏳ | Subsidios (16/negocio/mes, 80/mes, 240 total, ₡80.000 / ₡100.000) configurables |
| Rol STAFF con acceso propio | ⏳ | El barbero aún no tiene cuenta propia |

## Fase 6 — Calidad y despliegue 🟡

| Tarea | Estado | Nota |
|---|---|---|
| Pruebas backend | ✅ | 36: unitarias + integración contra PostgreSQL 17 embebido |
| Pruebas app | ✅ | 14: formatos, modelos, navegación, flujo de reserva, cuenta regresiva |
| Build web release | ✅ | `flutter build web` |
| Build Android | ⚠️ | Falta aceptar licencias: `flutter doctor --android-licenses` |
| Notificaciones (FCM) | ⏳ | |
| Recuperar contraseña / verificar correo | ⏳ | Requiere proveedor de correo |
| Límite de intentos de acceso | ⏳ | |
| Sacar `embedded-postgres` del artefacto de producción | ⏳ | Perfil de Maven |
| Despliegue | ⏳ | |

## Integraciones pendientes (no simuladas)

PostGIS · almacenamiento de imágenes · FCM · correo · pagos · Google Maps (opcional).
