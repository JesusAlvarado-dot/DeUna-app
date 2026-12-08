# Plan por fases y estado

Leyenda: ✅ hecho · 🟡 parcial · ⏳ pendiente · 👤 requiere una acción tuya (cuentas, pagos, firmas)

Última actualización: 2026-12-07.

| Fase | Estado | Resumen |
|---|---|---|
| 1. Cimientos | ✅ | Monorepo, Flutter, Spring Boot 4.1 / Java 21, ADRs |
| 2. Diseño y pantallas | ✅ | Sistema de diseño DEUNA, navegación adaptable, íconos de marca |
| 3. Autenticación y API | ✅ | JWT, roles, verificación de correo, recuperar contraseña, borrar cuenta |
| 4. Negocio | ✅ | Cercanía, disponibilidad, retención de 10 min, reservas, reseñas, favoritos, fotos |
| 5. Paneles y comisiones | ✅ | Panel de barbería, panel de administración, comisión y promoción de lanzamiento |
| 6. Calidad y despliegue | ✅ 👤 | 58 + 17 pruebas, CI, Docker, HTTPS, respaldos. Falta tu VPS, dominio y cuentas |
| 7. IA con Claude | ⏳ | Decidido para después del lanzamiento |
| Seguridad y defensa activa | ✅ | Sesiones revocables, bloqueo de cuentas, trampas y credenciales señuelo, bloqueo automático de IPs, alertas, panel `/admin/seguridad`, CSP, CI de seguridad (`docs/seguridad.md`) |
| Categoría Uñas | ✅ | Salones de uñas y manicuristas: tipos de servicio propios, "De una" por categoría, panel y alta en /admin |

## Lo que hace distinto agendar con DEUNA

| Función | Qué resuelve |
|---|---|
| **De una** | "Quiero un corte (o uñas) ya": el primer espacio libre de todos los negocios cercanos de la categoría, en un toque |
| **Espacio congelado 10 min** | Nadie te gana el horario mientras confirmás; nunca hay doble reserva |
| **Repetir mi última cita** | Mismo barbero o manicurista y servicio, en la fecha que te toca según tu frecuencia |
| **Lista de espera** | Día lleno: te avisamos si alguien cancela en tu franja |
| **Recordatorios + "Sí voy"** | Menos ausencias; el negocio sabe quién confirmó |
| **Historial de ausencias** | El negocio ve si un cliente suele no llegar antes de aceptar |
| **Reseñas verificadas** | Solo reseña quien completó la cita |

## Pendiente (no simulado)

| Qué | Estado | Qué hace falta |
|---|---|---|
| Despliegue real | 👤 | VPS, dominio, Brevo, Cloudinary (`docs/despliegue.md`) |
| Revisión legal | 👤 | Textos y acuerdo listos en la app y `docs/legal/`; falta revisión de abogada/o, titular, PRODHAB y Hacienda |
| Google Play / App Store | 👤 | Cuentas de desarrollador, llave de firma, Mac para iOS |
| Notificaciones push | ⏳ | Proyecto de Firebase (hoy: avisos en la app + correo) |
| Cobro de comisiones | ⏳ | Proveedor de pagos y facturación electrónica |
| IA con Claude (fase 7) | ⏳ | Asistente para reservar en lenguaje natural y resúmenes de reseñas; llave de la API |
| Doble factor (TOTP) para administración | ⏳ | Ver `docs/seguridad.md` |
| Cuenta de barbero o manicurista (STAFF) | ⏳ | Definir permisos |
| Otras categorías (salones de belleza, spas, lavacar) | ⏳ | Se muestran como "pronto"; activarlas sigue la regla de categorías de `CLAUDE.md` |
| Promoción para salones de uñas | ⏳ | La promoción de fundadoras actual es de 5 barberías; decidir si habrá una para uñas |
| PostGIS | ⏳ | Al superar ~1.000 barberías (ADR-002) |
| Varias instancias de la API | ⏳ | Mover el límite de intentos a Redis o al proxy |

## Fase 7 — IA con Claude (propuesta acordada para después del lanzamiento)

- **Asistente para reservar:** "quiero un fade mañana después de las 5 cerca de San Pedro" →
  Claude usa herramientas de la API (buscar espacios, precios, barberos) y propone opciones;
  la persona confirma (Claude nunca reserva por su cuenta).
- **Resumen de reseñas** por barbería, generado una vez al día.
- **Ayuda al dueño** para redactar la descripción y responder reseñas.
- Modelo previsto: Claude Opus 5.5, con caché de instrucciones; costo estimado de
  US$0,01–0,05 por conversación. Sin datos personales en los mensajes a la API.
