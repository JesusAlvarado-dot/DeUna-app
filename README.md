# DEUNA

Plataforma costarricense para encontrar, comparar y reservar servicios cercanos.
Arranca con barberías y salones de uñas; la arquitectura está pensada para sumar salones de
belleza, spas, lavacar, talleres y otros servicios profesionales sin rehacer el núcleo.

- Idioma: español · País: Costa Rica · Moneda: CRC · Zona horaria: `America/Costa_Rica`.
- Documentación: [docs/](docs/) — empezá por [docs/arquitectura.md](docs/arquitectura.md) y [docs/fases.md](docs/fases.md).

## Probarla ya (modo demostración)

```powershell
.\scripts\demo.ps1
```

Levanta la API con un PostgreSQL 17 **embebido** (Maven lo descarga, no hay que instalar nada)
y 8 barberías y 5 salones de uñas **ficticios** en el GAM, y abre la app en Chrome. Cuentas de prueba
(contraseña `DeunaDemo2026`, solo existen en el modo demo):

| Rol | Correo | Para probar |
|---|---|---|
| Cliente | `cliente@demo.deuna.cr` | Buscar cerca, reservar, retención de 10 min, reseñar una cita completada |
| Dueño (barbería) | `dueno.la-esquina@demo.deuna.cr` | Panel: solicitudes, agenda, servicios, equipo, fotos, horario, estadísticas |
| Dueño (uñas) | `dueno.esmalte-co@demo.deuna.cr` | El mismo panel para un salón de uñas (manicuristas, manicura, pedicura…) |
| Administración | `admin@demo.deuna.cr` | Negocios de cada categoría, promoción de fundadoras, comisión, actividad |

Los otros 7 dueños siguen el patrón `dueno.<slug>@demo.deuna.cr` (`corte-tico`, `navaja-fina`,
`don-chepe`, `fade-factory`, `guaria`, `pura-barba`, `old-school`); los de uñas, `nail-bar-guayabo`,
`manos-de-seda`, `coral-nails` y `unas-de-mari`. Si ya tenías la base demo de antes, la API le
agrega los salones de uñas al arrancar sin borrar nada. Los datos se guardan en
`backend/.demo-db`; borrá esa carpeta para empezar de cero.

## Qué hace hoy

**Agendar distinto:** "De una" (el primer espacio libre de todos los negocios cercanos de la
categoría, en un toque) · el espacio queda **congelado 10 minutos** mientras confirmás · **repetir mi último
corte** con el mismo barbero en la fecha que te toca · **lista de espera** cuando el día está
lleno · **recordatorios** con "Sí voy" · reseñas solo de citas completadas.

**Cliente:** ubicación GPS · barberías y salones de uñas cercanos con filtros y mapa · ficha con
fotos, precios, barberos o manicuristas y reseñas · reservas, historial, favoritos, avisos · cuenta con correo verificado,
recuperación de contraseña y eliminación.

**Negocio (barbería o salón de uñas):** solicitudes, agenda, aceptar/rechazar/completar/no llegó · servicios, equipo,
fotos, horario · ingresos, comisión y subsidio de la promoción.

**Administración DEUNA:** alta de negocios por categoría (invita al dueño), aprobar y suspender, promoción de
fundadoras con todos sus límites, comisión configurable, actividad.

**Sin pasarela de pago:** el cliente paga en la barbería. La comisión se registra, no se cobra
automáticamente.

## Producción

Docker en un VPS: PostgreSQL + API + web con HTTPS automático (Caddy) + respaldo diario.
Guía paso a paso: [docs/despliegue.md](docs/despliegue.md). Lista de lanzamiento (cuentas,
legal, tiendas): [docs/lanzamiento.md](docs/lanzamiento.md). Reglas de comisión y promoción:
[docs/negocio.md](docs/negocio.md).

## Stack

| Parte | Tecnología |
|---|---|
| App (web, Android, iOS) | Flutter 3.44 · Dart 3.12 · Riverpod 3 · go_router · dio · flutter_map · geolocator |
| API | Java 21 · Spring Boot 4.1 · Spring Security (JWT) · Spring Data JPA · Flyway · springdoc-openapi |
| Datos | PostgreSQL 17 (PostGIS pendiente, ver ADR-002) |
| Servicios | Brevo (correo) · Cloudinary (fotos) · OpenStreetMap (mapa) |
| Despliegue | Docker Compose · Caddy · GitHub Actions |

## Estructura

```
/frontend   App Flutter (lib/, test/)
/backend    API Spring Boot (src/main, src/test, db/)
/docs       Arquitectura, ADRs, despliegue, lanzamiento, reglas de negocio
/deploy     Docker Compose, Caddyfile, scripts de despliegue y restauración
/scripts    demo.ps1
```

## Desarrollo

### API

```powershell
cd backend
.\mvnw.cmd spring-boot:run "-Dspring-boot.run.profiles=demo"   # embebida + datos ficticios
.\mvnw.cmd test                                                  # 58 pruebas (unitarias + integración)
```

- Salud: http://localhost:8080/actuator/health
- Documentación de la API: http://localhost:8080/swagger-ui.html
- Contra tu PostgreSQL local (sin perfil demo): ver [docs/base-de-datos.md](docs/base-de-datos.md)
  y las variables en [backend/.env.example](backend/.env.example).

Las pruebas de integración usan su propio PostgreSQL 17 embebido y desechable: no necesitan
Docker ni una base instalada.

### App

```powershell
cd frontend
flutter run -d chrome --web-port 5173                           # API en http://localhost:8080
flutter run -d emulator-5554 --dart-define=DEUNA_API_URL=http://10.0.2.2:8080   # emulador Android
flutter analyze
flutter test
```

## Convenciones

- Código, comentarios, commits y documentación en español; identificadores en inglés.
- Commits convencionales: `feat:`, `fix:`, `chore:`, `docs:`, `test:`.
- Nada de credenciales en el repositorio: solo variables de entorno y archivos `*.example`.
- Dinero siempre en colones enteros ([ADR-003](docs/adr/ADR-003-dinero-en-colones-enteros.md)).

## Estado

Listo para producción del lado del código. Falta lo que requiere tus cuentas (VPS, dominio,
Brevo, Cloudinary, tiendas) y la revisión legal: ver [docs/lanzamiento.md](docs/lanzamiento.md).
Plan y siguientes pasos (incluida la IA con Claude): [docs/fases.md](docs/fases.md).
