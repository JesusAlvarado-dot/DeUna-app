# ADR-003: Dinero como enteros en colones

- Estado: Aceptado (2026-11-30) — aplicado en el esquema (`BIGINT`), en `Money.percentOf` y en la app (`int`). Reversible mientras no haya cobros reales.

## Contexto

DEUNA opera en colones (CRC). Precios, comisiones (8 %), subsidios y presupuestos se calculan y
se suman; los errores de redondeo con `double`/`float` son inaceptables en dinero. En la práctica
comercial costarricense los montos no usan céntimos (₡4.000, ₡320).

## Decisión

- Representar todo monto como **entero en colones**: `long` en Java, `BIGINT` en PostgreSQL,
  `int` en Dart. Un value object `Money`/`Colones` en `shared` encapsula suma, porcentaje y formato.
- Porcentajes como enteros en **puntos base** (8 % = `800`) para que la configuración de comisión
  no use decimales.
- Redondeo de comisiones: **medio hacia arriba** al colón entero (`HALF_UP`), calculado una sola
  vez al completar la reserva y guardado en la tabla, no recalculado después.
  *Pendiente (Fase 5): hoy el panel muestra la comisión del mes estimada sobre los ingresos.*

## Alternativas

1. **`NUMERIC(14,2)` con céntimos.** Más general (sirve si algún día se cobran en USD o se
   necesitan céntimos), pero obliga a `BigDecimal` en todo el código y a decidir redondeos en
   más lugares.
2. **Enteros en céntimos** (como hacen las pasarelas). Preciso, pero multiplica por 100 montos
   que nadie expresa así en Costa Rica y confunde al leer la base.

## Consecuencias

- Si en el futuro se agrega otra moneda, el value object debe llevar la moneda y la escala.
- Las pasarelas de pago suelen pedir céntimos: la conversión vive en el adaptador de pagos, no
  en el dominio.
