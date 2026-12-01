# Reglas de negocio

## Reserva

1. El cliente elige servicio, barbero (o "sin preferencia") y horario.
2. **Apartar**: el espacio queda congelado 10 minutos (`HELD`). Nadie más lo ve. Si no confirma,
   se libera solo. Un cliente tiene una sola retención a la vez.
3. **Confirmar** → `PENDING`: la barbería recibe la solicitud (aviso en la app y por correo).
4. La barbería **acepta** (`CONFIRMED`) o **rechaza** (`REJECTED`).
5. Recordatorio el día antes y 2 h antes; el cliente puede tocar **"Sí voy"** o cancelar.
6. Después de la hora: **Completada** (`COMPLETED`, habilita la reseña y liquida la comisión)
   o **No llegó** (`NO_SHOW`, sin comisión; el negocio ve cuántas ausencias tiene el cliente).
7. Cancelar: el cliente o el negocio, antes de la hora. Al cancelar o rechazar, se avisa a
   quienes estén en la **lista de espera** de esa franja.

En producción solo pueden apartar las cuentas con **correo confirmado** (evita reservas falsas).

## Comisión

- **8 %** del precio de cada cita **completada**, configurable desde /admin → Configuración.
- Se calcula una vez al completar, con el porcentaje vigente, y queda guardada en la cita.
  Cambiar el porcentaje no altera citas anteriores.
- Montos en colones enteros, redondeo medio hacia arriba: 8 % de ₡4.000 = **₡320**.
- Las citas canceladas, rechazadas, vencidas o ausentes **nunca** generan comisión.
- DEUNA **no cobra automáticamente**: registra lo que cada barbería debe (panel y /admin).

## Promoción de lanzamiento (barberías fundadoras)

Valores iniciales (todos editables en /admin → Promoción):

| Regla | Valor |
|---|---|
| Barberías fundadoras | 5 |
| Duración | 3 meses (fechas que fija el administrador) |
| Cobertura | DEUNA cubre el 8 %: la barbería recibe el 100 % |
| Máximo por barbería al mes | 16 citas subsidiadas |
| Máximo por mes (todas) | 80 |
| Máximo total | 240 |
| Presupuesto de subsidios | ₡80.000 |
| Presupuesto total de lanzamiento | ₡100.000 |

Al completar una cita de una fundadora, dentro de las fechas y con la promoción activa, se
subsidia **solo si** no se superó ningún límite ni el presupuesto; si no, se cobra la comisión
normal. Al terminar la promoción, se aplica la comisión normal automáticamente. La asignación
bloquea la promoción en la base, así que dos citas completadas al mismo tiempo no pueden pasarse
del presupuesto.
