# DEUNA

Plataforma costarricense para encontrar, comparar y reservar servicios cercanos.
Arranca con barberías; la arquitectura está pensada para sumar salones, estudios de
uñas, spas, lavacar, talleres y otros servicios profesionales sin rehacer el núcleo.

- Idioma: español · País: Costa Rica · Moneda: CRC · Zona horaria: `America/Costa_Rica`.
- Documentación: [docs/](docs/) — empezá por [docs/arquitectura.md](docs/arquitectura.md) y [docs/fases.md](docs/fases.md).

## Probarla ya (modo demostración)

```powershell
.\scripts\demo.ps1
```

Levanta la API con un PostgreSQL 17 **embebido** (Maven lo descarga, no hay que instalar nada)
y 8 barberías **ficticias** en el GAM, y abre la app en Chrome. Cuentas de prueba
(contraseña `DeunaDemo2026`, solo existen en el modo demo):

| Rol | Correo | Para probar |
|---|---|---|
| Cliente | `cliente@demo.deuna.cr` | Buscar cerca, reservar, retención de 10 min, reseñar una cita completada |
| Dueño | `dueno.la-esquina@demo.deuna.cr` | Panel: solicitudes, agenda, servicios, equipo, horario, estadísticas |

Los otros 7 dueños siguen el patrón `dueno.<slug>@demo.deuna.cr` (`corte-tico`, `navaja-fina`,
`don-chepe`, `fade-factory`, `guaria`, `pura-barba`, `old-school`). Los datos se guardan en
`backend/.demo-db`; borrá esa carpeta para empezar de cero.

## Qué hace hoy

**Cliente:** ubicación GPS (o San José aproximado si no da permiso, siempre avisado) · barberías
cercanas por distancia, calificación o precio · filtros por precio, calificación y radio · mapa
(OpenStreetMap) · ficha con galería, servicios y precios, barberos con su calificación, horario y
reseñas · reserva: servicio → barbero preferido (o sin preferencia) → día → hora · **el espacio
queda congelado 10 minutos** mientras confirma, con cuenta regresiva · historial, cancelar,
reseñas verificadas (solo de citas completadas) · favoritos · perfil.

**Barbería:** inicio con citas de hoy, solicitudes por confirmar, ingresos del mes y comisión
estimada (8 %) · aceptar, rechazar, completar y cancelar citas · agenda por día y barbero ·
servicios y precios · equipo · datos del negocio, ubicación y horario semanal. Cada dueño solo ve
y toca su propio negocio (verificado en el servidor).

**Sin pasarela de pago:** el cliente paga en la barbería. No hay cobros reales.

## Stack

| Parte | Tecnología |
|---|---|
| App (web, Android, iOS) | Flutter 3.44 · Dart 3.12 · Riverpod 3 · go_router · dio · flutter_map · geolocator |
| API | Java 21 · Spring Boot 4.1 · Spring Security (JWT) · Spring Data JPA · Flyway · springdoc-openapi |
| Datos | PostgreSQL 17 (PostGIS pendiente, ver ADR-002) |

## Estructura

```
/frontend   App Flutter (lib/, test/)
/backend    API Spring Boot (src/main, src/test, db/)
/docs       Arquitectura, ADRs, guías y estado por fases
/scripts    demo.ps1
```

## Desarrollo

### API

```powershell
cd backend
.\mvnw.cmd spring-boot:run "-Dspring-boot.run.profiles=demo"   # embebida + datos ficticios
.\mvnw.cmd test                                                  # 36 pruebas (unitarias + integración)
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

Fases 1 a 4 funcionales, Fase 5 parcial (panel de negocio sí; panel de administración y
promociones no). Detalle y pendientes en [docs/fases.md](docs/fases.md).
