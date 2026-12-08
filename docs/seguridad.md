# Seguridad de DEUNA

Cómo está protegida la plataforma, qué trampas tiene para atacantes y qué hacer si algo pasa.
El código vive en `backend/src/main/java/cr/deuna/api/defense` (pruebas en
`DefenseIntegrationTest`).

## Capas

| Capa | Qué hace | Dónde |
|---|---|---|
| HTTPS + cabeceras | HSTS, CSP estricta en la app web, sin iframes, sin `Server` | `deploy/Caddyfile` |
| Red | La base y la API no publican puertos; la base no tiene salida a internet | `deploy/docker-compose.yml` |
| Contenedores | API de solo lectura, sin privilegios de Linux, usuario sin root | `docker-compose.yml`, `backend/Dockerfile` |
| Contraseñas | BCrypt; se rechazan las de diccionario y las que contienen el correo | `PasswordPolicy` |
| Sesiones | JWT HS256 revocable: cambiar o restablecer la clave, "cerrar sesión en todos lados" o eliminar la cuenta invalidan los tokens viejos. Administración: 8 h | `SessionValidator`, `TokenService` |
| Acceso | Límite por IP (10 cada 10 min) + bloqueo por correo tras 5 claves malas (15 min, se duplica) | `RateLimitFilter`, `LoginGuard` |
| Autorización | Rol por ruta + propiedad del recurso en cada servicio | `SecurityConfig`, servicios |
| Defensa activa | Trampas, credenciales señuelo, puntos por IP y bloqueo automático | `defense/` |
| Registro y alertas | Eventos en `security_events`, correo a la administración, panel `/admin/seguridad` | `ThreatMonitor`, `SecurityAlerts` |
| CI | Secretos en el historial (gitleaks), CodeQL, Dependabot, validación de Caddy y Compose | `.github/` |

## Trampas

Nadie legítimo cae en ellas: la app nunca usa esas rutas ni esas credenciales.

- **Rutas trampa.** `/.env`, `/.git`, `/wp-admin`, `/phpmyadmin`, `/actuator/env`,
  `/api/v1/internal`, `/respaldos`… (lista completa en `TrapFilter.BAIT_PREFIXES` y en el
  `@trampas` del Caddyfile). Un solo pedido bloquea la IP. Responden un 404 igual al de cualquier
  ruta inexistente, para que el atacante no note la trampa. `robots.txt` "esconde"
  `/respaldos/` y `/api/v1/internal/`: los bots honestos no entran y los curiosos sí.
- **`.env` falso con credenciales señuelo.** `/.env` devuelve un archivo creíble con un correo de
  administración, una clave, una clave de base de datos y una llave de API. Son inventadas
  (derivadas del secreto del JWT, distintas en cada instalación). Si alguien después intenta entrar
  con ese correo o esa clave, o manda esa llave, sabemos que leyó el archivo robado: se registra
  como **crítico** y se bloquea su IP aunque venga de otra conexión. El login responde igual que
  una clave incorrecta.
- **Tokens manipulados.** Un JWT con la firma cambiada, `alg: none` o mal formado suma puntos. Uno
  vencido o de una sesión cerrada no (es normal).
- **Escalar privilegios.** Un cliente pidiendo `/api/v1/admin/...` o un dueño tocando el negocio de
  otro suma puntos y queda registrado con su usuario.
- **Sondeos.** Inyección SQL, XSS, Log4Shell, recorrido de rutas y herramientas como sqlmap o nikto
  en la URL o en las cabeceras. No se cortan (las consultas son parametrizadas y no les sirven),
  pero suman puntos.

## Puntos y bloqueos

Cada evento suma puntos a la IP durante 60 minutos; con **100** queda bloqueada (403
`ACCESS_BLOCKED` en todo). La duración crece si reincide: **1 h → 6 h → 24 h → 7 días**. Los
bloqueos sobreviven a un reinicio.

| Evento | Puntos | Gravedad |
|---|---|---|
| Ruta trampa / credencial señuelo | 100 (bloqueo inmediato) | Crítica |
| Token manipulado, escalar privilegios, sondeo de inyección | 25 | Alta |
| Recurso ajeno, límite de intentos, cuenta bloqueada | 10 | Media |
| Clave incorrecta | 3 | Baja |
| Ruta inexistente de la API | 2 | Baja |

Los valores están en `application.yml` (`deuna.defense`) y en `ThreatKind`.

**Alertas:** un bloqueo o una trampa manda un correo a todas las cuentas de administración (como
mucho uno cada 10 minutos; el resto queda en el panel).

**Retención:** eventos 90 días, historial de bloqueos 90 días, intentos de acceso 24 h. Está
declarado en la Política de privacidad.

## Si te bloqueás vos

Pasa si, por ejemplo, probás `/.env` desde tu casa. Opciones:

1. Configurá `DEUNA_TRUSTED_IPS` con tu IP fija en `deploy/.env` (nunca se bloquea; sus eventos sí
   se registran) y reiniciá la API.
2. Entrá desde otra conexión (datos del celular) a `/admin/seguridad` y tocá **Desbloquear**.
3. Esperá a que venza (1 h la primera vez).
4. Por consola en el VPS:
   `docker compose exec db psql -U deuna -c "UPDATE ip_blocks SET blocked_until = now() WHERE ip = 'TU_IP'"`
   y reiniciá la API (`docker compose restart api`) para que olvide el bloqueo en memoria.

## Si algo pasa (respuesta a incidentes)

1. **Mirá** `/admin/seguridad`: qué IP, qué rutas, qué usuario.
2. **Bloqueá** a mano desde el panel lo que no se haya bloqueado solo.
3. **Si una cuenta real se vio comprometida:** pedile a la persona que cambie la clave (se cierran
   todas sus sesiones) o restablecela vos con "¿Olvidaste tu contraseña?" a su correo.
4. **Si se filtró un secreto** (`DEUNA_JWT_SECRET`, clave de la base, llaves de Brevo o Cloudinary):
   cambialo en `deploy/.env` y en el proveedor, y reiniciá (`docker compose up -d`). Cambiar el
   secreto del JWT cierra **todas** las sesiones y cambia las credenciales señuelo.
5. **Si hay que avisar a personas usuarias** (sus datos se vieron expuestos), la Ley 8968 obliga a
   informarles y a la PRODHAB: ver `docs/legal/prodhab.md`.

## Límites (para no tener falsa seguridad)

- **IPs compartidas.** En Costa Rica muchas conexiones móviles comparten IP (CGNAT). Por eso los
  errores normales suman poco y solo las trampas bloquean de una vez; aun así, un bloqueo puede
  afectar a otras personas de esa IP por un rato.
- **Una sola instancia.** Puntos y bloqueos en memoria (con respaldo en la base). Con varias
  instancias de la API habría que moverlos a Redis.
- **La IP es confiable solo detrás de Caddy.** Si alguna vez se publica el puerto 8080 de la API,
  cualquiera podría inventarse la IP con `X-Forwarded-For`. El CI falla si eso pasa.
- **Rotar el secreto del JWT** hace que cada app con sesión abierta presente una vez un token con
  firma inválida (25 puntos para su IP). Con IPs compartidas podría sumar un bloqueo: hacelo en
  horas de poco uso y revisá el panel después.
- **La CSP es estricta.** Si se suma un servicio externo (analítica, otro mapa, otro proveedor de
  fotos), hay que agregarlo a la CSP del Caddyfile o el navegador lo bloquea.
- **Ataques de volumen (DDoS).** Esto no los frena: hace falta un proxy delante (por ejemplo
  Cloudflare) o la protección del proveedor del VPS.

## Pendiente

| Qué | Por qué |
|---|---|
| Doble factor (TOTP) para administración | Una clave robada de admin hoy alcanza |
| Aplicar en el VPS el cortafuegos y el SSH solo con llave | Ya están los pasos en `docs/despliegue.md`; dependen de tu servidor |
| Proxy anti-DDoS delante (Cloudflare u otro) | Ataques de volumen |
| Prueba de penetración externa antes de crecer | Una mirada de afuera encuentra lo que uno no ve |
