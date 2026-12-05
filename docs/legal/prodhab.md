# Protección de datos (Ley 8968 y PRODHAB)

> Guía práctica para operar DEUNA. **No es asesoría legal**: confirmá con una persona abogada si
> tenés que inscribir la base de datos y cómo hacerlo.

## 1. ¿Hay que inscribir la base de datos?

La Ley 8968 pide inscribir ante la **Agencia de Protección de Datos de los Habitantes (PRODHAB)**
las bases de datos que se usan con fines de distribución, difusión o comercialización. DEUNA trata
datos de clientes y se los da a las barberías para atender cada reserva, así que **es probable que
aplique**. La inscripción tiene un costo anual. Decidilo con tu abogada/o antes de abrir al
público.

Para inscribirla te van a pedir, entre otras cosas, la información de las secciones 2 y 3.

## 2. Inventario de datos

| Dato | Para qué | Dónde se guarda | Quién lo ve | Cuánto tiempo |
|---|---|---|---|---|
| Nombre, correo, teléfono (opcional) | Cuenta y reservas | PostgreSQL (servidor) | La persona, el equipo de DEUNA; la barbería ve nombre y teléfono | Hasta eliminar la cuenta (luego se anonimiza) |
| Contraseña | Acceso | PostgreSQL, cifrada BCrypt | Nadie | Hasta eliminar la cuenta |
| Reservas (servicio, barbero, hora, estado, nota) | Gestionar citas y comisiones | PostgreSQL | La persona y la barbería de esa cita | Indefinido, anonimizadas al eliminar la cuenta; la nota se borra |
| Ausencias | Que la barbería decida si acepta | PostgreSQL | Barberías que reciben sus solicitudes (solo el número) | Igual que las reservas |
| Reseñas | Mostrar opiniones | PostgreSQL | Público (nombre + inicial) | Indefinido, como "Usuario eliminado" al borrar la cuenta |
| Favoritos, lista de espera, avisos | Funciones de la app | PostgreSQL | La persona | Se borran al eliminar la cuenta |
| Ubicación | Ordenar por distancia | No se guarda | — | — |
| IP y datos de conexión | Seguridad y límite de intentos | Memoria del servidor y registros técnicos (rotan a 100 MB) | Equipo técnico | Corto plazo |
| Fotos de barberías y equipo | Mostrar el negocio | Cloudinary (EE. UU.) | Público | Mientras el negocio las mantenga |
| Correos enviados | Avisos de la cuenta y las reservas | Brevo (Francia) | Brevo como proveedor | Según la política de Brevo |
| Copias de seguridad | Recuperación | Volumen `backups` del servidor | Equipo técnico | 14 días |

**No se recogen** datos sensibles ni datos de tarjetas.

## 3. Medidas de seguridad

- HTTPS en todo (Caddy con certificados automáticos) y encabezados de seguridad.
- Contraseñas con BCrypt. Enlaces de verificación y recuperación de un solo uso, guardados como
  hash SHA-256.
- Sesiones JWT con vencimiento. Límite de intentos en acceso, registro y recuperación.
- Autorización en el servidor: cada barbería solo accede a sus datos. Las rutas de administración
  solo están disponibles para el rol ADMIN.
- La base de datos no está expuesta a internet: solo la API llega a ella por la red interna de
  Docker.
- Respaldo diario comprimido, con 14 días de retención.
- Secretos solo en variables de entorno (`deploy/.env`), nunca en el repositorio.

## 4. Cómo atender una solicitud de derechos

Una persona puede pedir **acceso, rectificación o eliminación** de sus datos, o **retirar su
consentimiento**. La política promete responder en **5 días hábiles** como máximo.

1. **Verificá la identidad**: la solicitud debe venir desde el correo de la cuenta. Si no, pedí que
   escriba desde ese correo.
2. **Acceso**: enviá sus datos (perfil, reservas, reseñas). Consulta de referencia:
   ```sql
   SELECT id, email, full_name, phone, created_at, accepted_terms_at, accepted_terms_version
     FROM users WHERE email = lower('correo@ejemplo.com');
   SELECT b.starts_at, b.service_name, b.staff_name, b.status, b.price_crc, bu.name AS negocio
     FROM bookings b JOIN businesses bu ON bu.id = b.business_id
    WHERE b.customer_id = '<id>' ORDER BY b.starts_at DESC;
   SELECT r.rating, r.comment, r.created_at FROM reviews r WHERE r.customer_id = '<id>';
   ```
3. **Rectificación**: la persona puede editar su nombre y teléfono en Perfil. Si pide otra cosa,
   corregila en la base.
4. **Eliminación**: la persona puede eliminar su cuenta en Perfil → "Eliminar mi cuenta". Si no
   tiene acceso, hacelo con el mismo proceso de la app (no borres filas a mano: rompe el historial
   de las barberías).
5. **Guardá constancia**: fecha de la solicitud, qué se pidió, qué se hizo y fecha de respuesta.

> Revisá las consultas con el esquema real (`docs/base-de-datos.md`) antes de usarlas.

## 5. Si hay un incidente de seguridad

1. **Contener**: cambiá los secretos afectados (`DEUNA_JWT_SECRET` invalida todas las sesiones,
   claves de Brevo y Cloudinary, contraseña de la base) y cerrá el acceso.
2. **Evaluar**: qué datos, de cuántas personas, desde cuándo.
3. **Avisar**: a las personas afectadas y a la PRODHAB, sin demora y dentro del plazo que fija el
   reglamento de la Ley 8968. Confirmá el plazo con tu abogada/o.
4. **Documentar**: qué pasó, qué se hizo y qué se cambió para que no vuelva a pasar.

## 6. Proveedores (encargados del tratamiento)

Revisá y guardá los acuerdos de tratamiento de datos (DPA) de cada proveedor:

- **Brevo**: correos. Tiene DPA estándar en su sitio.
- **Cloudinary**: fotos. Tiene DPA estándar.
- **Proveedor del VPS**: el que elijas. Anotá aquí su nombre y país, y agregalo a la Política de
  privacidad si querés nombrarlo.
- **OpenStreetMap**: los mosaicos del mapa se piden a sus servidores (reciben la IP de quien mira
  el mapa). Si el tráfico crece, conviene un proveedor de mapas con contrato.
