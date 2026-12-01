# Arquitectura de DEUNA

## Vista general

```
 Flutter (web · Android · iOS)
   │  HTTPS / JSON  (/api/v1/…, JWT en Fase 3)
   ▼
 API Spring Boot 4.1 (Java 21)
   │  JDBC
   ▼
 PostgreSQL 17 (embebido en demo/pruebas; PostGIS pendiente)
```

Un solo repositorio con dos aplicaciones independientes. El backend no conoce al frontend:
expone una API REST documentada (OpenAPI) que mañana puede consumir otra app o un panel web.

## Backend

### Organización por módulos de negocio

Paquete raíz `cr.deuna.api`. Un paquete por módulo, con sus entidades, repositorios, servicios y
controladores juntos mientras sea pequeño:

| Módulo | Responsabilidad | Estado |
|---|---|---|
| `auth`, `users` | Registro, inicio de sesión, JWT, perfil | ✅ |
| `businesses` | Establecimientos, horario, fotos, servicios, personal, búsqueda por cercanía | ✅ |
| `scheduling` | Cálculo de espacios disponibles (`SlotCalculator`, lógica pura) | ✅ |
| `bookings` | Retención de 10 min, confirmación, cancelación, expiración | ✅ |
| `reviews` | Reseñas verificadas | ✅ |
| `favorites` | Favoritos del cliente | ✅ |
| `owner` | Panel del negocio | ✅ |
| `experience` | "De una", repetir corte, lista de espera | ✅ |
| `billing` | Comisión al completar y subsidio de la promoción | ✅ |
| `admin` | Panel de administración DEUNA | ✅ |
| `notifications` | Avisos en la app (+ correo); push FCM pendiente | 🟡 |
| `email`, `storage` | Brevo / registro local; Cloudinary / disco local | ✅ |
| `demo` | Datos ficticios (solo perfil demo) | ✅ |
| `config`, `shared` | Seguridad, JWT, límite de intentos, reloj, base embebida, errores, dinero | ✅ |

Regla: los controladores solo traducen HTTP ↔ servicio; las reglas de negocio viven en servicios
y entidades (p. ej. `Booking` valida sus propias transiciones). Si un módulo crece, se divide en
`api` / `application` / `domain` / `infrastructure`.

### Convenciones de API

- Prefijo `/api/v1`. Cuerpos JSON con claves en `camelCase` (default de Jackson y convención de Dart).
- Errores en formato Problem Details (RFC 9457) mediante `ProblemDetail` de Spring, con `code` propio para que la app traduzca mensajes.
- Listados paginados: `page`, `size`, `sort`; respuesta con `content`, `page`, `totalElements`.
- Documentación generada por springdoc en `/v3/api-docs` y `/swagger-ui.html`.

### Seguridad

- API sin estado; sin CSRF ni sesiones. Contraseñas con BCrypt (Fase 3).
- JWT firmado por la API (Spring Security OAuth2 Resource Server + Nimbus, ya en el `pom`).
- Roles: `CUSTOMER`, `BUSINESS_OWNER`, `STAFF`, `ADMIN`. La autorización se verifica en el
  servidor por recurso: un dueño solo accede a su establecimiento; un intento ajeno responde 403
  y queda en el registro.

### Datos

- Esquema gobernado por **Flyway** (`db/migration/V<n>__descripcion.sql`); Hibernate solo valida.
- Ubicaciones como latitud/longitud; cercanía con Haversine en SQL. PostGIS (`geography` + GiST) queda para cuando crezca (ADR-002).
- Tiempo en `timestamptz` (UTC); la zona de presentación es `America/Costa_Rica` (sin horario de verano).
- Dinero como entero en colones (`BIGINT`), ver ADR-003.
- Borrado lógico (`deleted_at`) para negocios, servicios y empleados: las reservas históricas los referencian.
- Anti-overbooking: la garantía final es la restricción de exclusión `bookings_no_overlap`
  (mismo barbero + `tstzrange` que se cruza, sobre estados vivos). Antes, el servicio calcula la
  disponibilidad, bloquea la fila del barbero y vuelve a verificar.
- Retención: al apartar, la reserva nace `HELD` con `hold_expires_at = ahora + 10 min`. La
  disponibilidad ignora las retenciones vencidas y un proceso cada minuto las marca `EXPIRED`.

## Frontend

```
lib/
  main.dart                 arranque (ProviderScope + DeunaApp)
  app/                      MaterialApp.router, rutas, idioma
  core/
    config/                 Env (dart-define)
    network/                Dio + token + ApiError; DeunaApi con todos los endpoints
    models/                 modelos que espejan la API
    data/                   providers compartidos (ficha, reservas, favoritos…)
    format/                 colones, horas y fechas de Costa Rica
    location/, maps/        GPS con respaldo explícito; DeunaMap (OSM)
    theme/, widgets/        sistema de diseño y componentes
  features/<feature>/
    application/            estado (Riverpod)
    presentation/           pantallas y widgets
```

- Estado: Riverpod. Navegación: go_router (deep links en web). HTTP: dio.
- Responsive desde 360 px; breakpoints compartidos en `core/theme` (Fase 2).
- Configuración por `--dart-define`; nunca secretos en el cliente.
- Mapas: `core/maps/deuna_map.dart` es la única pieza que conoce flutter_map/OSM.

## Integraciones externas (todas pendientes)

| Integración | Estado |
|---|---|
| Firebase Cloud Messaging | Pendiente — requiere proyecto de Firebase |
| Correo transaccional | Brevo (`EmailSender`); en desarrollo solo se registra |
| Almacenamiento de imágenes | Cloudinary (`ImageStorage`); disco local en desarrollo |
| Mapas | OpenStreetMap activo detrás de `DeunaMap`; Google Maps opcional |
| Pagos | Pendiente — sin cobros reales hasta tener proveedor autorizado |
| IA (Claude) | Fase 7, después del lanzamiento |
| PostgreSQL de pruebas | Embebido (zonky); Testcontainers opcional cuando haya Docker |
