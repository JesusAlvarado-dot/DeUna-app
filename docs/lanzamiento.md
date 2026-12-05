# Lista para el lanzamiento

Lo que ya está hecho en el código y lo que **solo vos podés hacer** (cuentas, pagos, firmas,
revisiones legales). Marcá cada punto antes de anunciar DEUNA.

## A. Hecho en el producto ✅

- Reservas con retención de 10 min, anti-doble-reserva en la base, aceptar/rechazar/completar.
- "De una", repetir corte, lista de espera, recordatorios con "Sí voy", ausencias.
- Cuentas: verificación de correo (obligatoria para reservar en producción), recuperar
  contraseña, eliminar cuenta, aceptación de términos.
- Panel de barbería (con fotos reales) y panel de administración (alta de barberías, aprobar,
  suspender, comisión, promoción con todos sus límites, actividad).
- Seguridad: HTTPS, contraseñas con BCrypt, JWT, límite de intentos, autorización por recurso,
  validación de fotos por contenido, cabeceras de seguridad, base sin puertos expuestos.
- Despliegue con Docker, respaldo diario, CI con 58 pruebas de API y 17 de la app.

## B. Tus cuentas y configuración (antes de publicar)

- [ ] Comprar el dominio y apuntar el DNS (ver `docs/despliegue.md` § 2).
- [ ] Contratar el VPS y desplegar (§ 3–4).
- [ ] **Brevo**: verificar el dominio remitente (SPF, DKIM, DMARC) y crear la API key.
- [ ] **Cloudinary**: crear la cuenta y copiar las credenciales.
- [ ] Probar en producción: registrarse, recibir el correo, confirmar, reservar, cancelar.
- [ ] Configurar monitoreo de `/actuator/health` y snapshots del VPS.
- [ ] Cambiar `hola@deuna.cr` (contacto en la app) si usás otro correo:
      `--dart-define=DEUNA_SUPPORT_EMAIL=...` al compilar.

## C. Legal (Costa Rica) ⚠️

Detalle completo en [docs/legal/README.md](legal/README.md).

- [ ] Definir el **titular** (persona física o sociedad) y completar en `deploy/.env`:
      `DEUNA_LEGAL_HOLDER_NAME`, `DEUNA_LEGAL_HOLDER_ID`, `DEUNA_LEGAL_ADDRESS`,
      `DEUNA_LEGAL_CONTACT_EMAIL`. Mientras falten, la app muestra "pendiente de publicar".
- [ ] **Revisión por una persona abogada** de los cinco textos de la app
      (`frontend/lib/features/legal/legal_texts.dart`) y del
      [acuerdo con las barberías](legal/acuerdo-establecimientos.md). Son una base redactada
      para DEUNA, no asesoría legal.
- [ ] **Ley 8968 (PRODHAB)**: decidir la inscripción de la base de datos y tener a mano los
      protocolos de derechos e incidentes ([legal/prodhab.md](legal/prodhab.md)).
- [ ] Firmar el **acuerdo comercial** con cada barbería (comisión, fundadoras, forma de pago).
- [ ] **Hacienda**: inscripción y facturación electrónica de las comisiones.
- [ ] **Marca**: registrar DEUNA en el Registro Nacional.
- [ ] Google Play: usar `/privacidad` y `/eliminar-cuenta` de tu dominio en la ficha.

## D. Barberías fundadoras

- [ ] Registrar las 5 desde **/admin → Barberías**; cada dueño carga servicios (con su *tipo*,
      para "De una"), barberos, horario y **fotos reales**.
- [ ] Aprobarlas, inscribirlas como fundadoras y **activar la promoción** con sus fechas reales.
- [ ] Explicarles el flujo: aceptar solicitudes, marcar "Completada" (si no, no hay reseña) y
      "No llegó".

## E. Google Play (Android)

- [ ] Cuenta de desarrollador de Google Play (pago único de US$25).
- [ ] Aceptar las licencias del SDK en tu compu: `flutter doctor --android-licenses`.
- [ ] Crear la llave de firma (guardala en un lugar seguro: si se pierde, no se puede
      actualizar la app):
      ```powershell
      keytool -genkey -v -keystore D:\llaves\deuna-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias deuna
      ```
- [ ] Crear `frontend/android/key.properties` (no se sube a git):
      ```
      storeFile=D:\\llaves\\deuna-upload.jks
      storePassword=...
      keyAlias=deuna
      keyPassword=...
      ```
- [ ] Compilar: `flutter build appbundle --release --dart-define=DEUNA_API_URL=https://tu-dominio`
- [ ] Ficha de la tienda: capturas, descripción, política de privacidad (URL
      `https://tu-dominio/privacidad`), formulario de *Seguridad de los datos* (ubicación
      aproximada, nombre, correo, teléfono; no se venden; se pueden borrar desde la app).

## F. App Store (iOS)

- [ ] Apple Developer Program (US$99/año) y una Mac con Xcode (no se puede compilar iOS en
      Windows; alternativa: Codemagic o GitHub Actions con runner macOS).
- [ ] Bundle ID `cr.deuna.deuna`, íconos ya generados, textos de permisos ya en `Info.plist`.
- [ ] `flutter build ipa --release --dart-define=DEUNA_API_URL=https://tu-dominio`

## G. Pendiente después del lanzamiento (no simulado)

| Qué | Por qué no está | Qué hace falta |
|---|---|---|
| Notificaciones push (FCM) | Requiere un proyecto de Firebase | Crear el proyecto; hoy los avisos llegan en la app y por correo |
| Cobro automático de comisiones | Requiere proveedor de pagos y facturación | Elegir pasarela (p. ej. Onvo, Tilopay) |
| Asistente con IA (Claude) | Decidido para la fase siguiente | Llave de la API de Claude; ver `docs/fases.md` |
| Cuenta propia para barberos (rol STAFF) | El dueño gestiona la agenda | Definir permisos del barbero |
| PostGIS | Haversine alcanza para cientos de barberías | Migrar al superar ~1.000 (ADR-002) |
