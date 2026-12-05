# Legal de DEUNA

> **No es asesoría legal.** Todo lo de esta carpeta y los textos de la app es una base redactada
> para DEUNA según la normativa de Costa Rica. Antes de abrir al público, hacelo revisar por una
> persona abogada (idealmente con experiencia en protección de datos y comercio electrónico).

## Qué ya está hecho

### En la app (y en la web, sin necesidad de iniciar sesión)

| Documento | Ruta | Para quién |
|---|---|---|
| Términos y condiciones | `/terminos` | Clientes |
| Política de privacidad | `/privacidad` | Todos |
| Normas de la comunidad | `/normas-comunidad` | Clientes y establecimientos |
| Términos para establecimientos | `/terminos-establecimientos` | Barberías |
| Eliminar tu cuenta | `/eliminar-cuenta` | Todos (Google Play pide este enlace) |
| Índice de todo lo legal | `/legal` | Todos |

- Los textos están en `frontend/lib/features/legal/legal_texts.dart`.
- Se llega desde la bienvenida (pie de página), desde el registro y desde Perfil.
- Cada documento muestra el **titular** (nombre o razón social, cédula, domicilio, correo). Esos
  datos se configuran en el servidor (`deploy/.env`). Mientras falten, la app dice "pendiente de
  publicar" y la API lo advierte al arrancar.

### Constancia de aceptación

- **Clientes**: al registrarse marcan "Soy mayor de 18 años y acepto los términos, la política de
  privacidad y las normas de la comunidad". Se guarda la fecha y la versión aceptada
  (`users.accepted_terms_at` y `users.accepted_terms_version`).
- **Dueños de barberías**: su panel les muestra un aviso para leer y aceptar los Términos para
  establecimientos. Se guarda la fecha y la versión (`users.business_terms_accepted_at` y
  `users.business_terms_version`). Si cambia la versión, el aviso vuelve a aparecer.

### Lo que la privacidad promete y el sistema cumple

- Contraseñas cifradas de un solo sentido (BCrypt), HTTPS, sesiones que vencen y límite de
  intentos de acceso.
- Cada barbería solo ve sus propias reservas. Del cliente ve el nombre, el teléfono, la nota de la
  reserva y cuántas ausencias tiene. **No** ve el correo.
- La ubicación no se guarda.
- Al **eliminar la cuenta** se cancelan las citas futuras (avisando a la barbería y a la lista de
  espera) y se borran favoritos, lista de espera activa, avisos y notas de las reservas. El nombre,
  correo y teléfono quedan anonimizados. Hay una prueba automática que lo verifica
  (`LegalIntegrationTest`).
- Las copias de seguridad se borran a los 14 días.

## Qué te toca hacer a vos

1. **Definir el titular.** Persona física o sociedad (S.R.L. o S.A.). Una sociedad separa tu
   patrimonio del negocio; lo decidís con tu abogada/o o contador/a.
2. **Completar en `deploy/.env`**: `DEUNA_LEGAL_HOLDER_NAME`, `DEUNA_LEGAL_HOLDER_ID`,
   `DEUNA_LEGAL_ADDRESS` y `DEUNA_LEGAL_CONTACT_EMAIL`. No hace falta recompilar la app.
3. **Revisión legal** de los cinco textos y del acuerdo con las barberías.
4. **Inscribirse en Hacienda** (actividad económica, facturación electrónica) para facturar las
   comisiones.
5. **PRODHAB**: valorar la inscripción de la base de datos y tener listos los protocolos. Ver
   [prodhab.md](prodhab.md).
6. **Firmar el acuerdo comercial** con cada barbería: [acuerdo-establecimientos.md](acuerdo-establecimientos.md).
7. **Registrar la marca DEUNA** en el Registro de la Propiedad Intelectual (Registro Nacional), para
   que nadie más la pueda usar. Conviene revisar antes que no exista una marca parecida en servicios
   de la clase 35 o 42.
8. **Google Play / App Store**: en la ficha, usar `https://<tu-dominio>/privacidad` como política de
   privacidad y `https://<tu-dominio>/eliminar-cuenta` como enlace para eliminar la cuenta, y
   completar la sección "Seguridad de los datos" con lo que dice la política (datos de cuenta,
   ubicación aproximada no guardada, sin publicidad ni venta de datos).

## Cuando cambies un texto

1. Editá `frontend/lib/features/legal/legal_texts.dart` y actualizá `legalVersion` y `legalUpdatedOn`.
2. Subí la misma versión en `backend/src/main/java/cr/deuna/api/legal/LegalVersions.java`.
   - Si cambian los Términos para establecimientos, el aviso de aceptación vuelve a aparecer en el
     panel de cada dueño.
3. Avisá a las personas usuarias por correo y en la app **al menos 15 días antes** (30 días a las
   barberías), como dicen los propios textos.

## Normativa de referencia

- **Ley 7472**, Promoción de la Competencia y Defensa Efectiva del Consumidor, y su reglamento
  (Decreto 37899-MEIC), que incluye las reglas de comercio electrónico: identificar al proveedor,
  informar con claridad y atender reclamos.
- **Ley 8968**, Protección de la Persona frente al Tratamiento de sus Datos Personales, y su
  reglamento (Decreto 37554-JP). La autoridad es la **PRODHAB**.
- **Ley 8454**, Certificados, Firmas Digitales y Documentos Electrónicos: validez de la aceptación
  electrónica.
- Normativa de **Hacienda** sobre comprobantes electrónicos, para facturar comisiones.
