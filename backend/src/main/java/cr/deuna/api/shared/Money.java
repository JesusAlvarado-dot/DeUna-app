package cr.deuna.api.shared;

import java.math.BigDecimal;
import java.math.RoundingMode;

/**
 * Operaciones con dinero en colones enteros (ver docs/adr/ADR-003). Nunca {@code double}.
 */
public final class Money {

  private static final BigDecimal BASIS_POINTS = BigDecimal.valueOf(10_000);

  private Money() {}

  /**
   * Porcentaje de un monto expresado en puntos base (800 = 8 %), redondeado al colón con
   * medio hacia arriba. Ej.: 8 % de ₡4.000 = ₡320.
   */
  public static long percentOf(long amountCrc, int basisPoints) {
    if (amountCrc < 0 || basisPoints < 0) {
      throw new IllegalArgumentException("Monto y porcentaje deben ser positivos");
    }
    return BigDecimal.valueOf(amountCrc)
        .multiply(BigDecimal.valueOf(basisPoints))
        .divide(BASIS_POINTS, 0, RoundingMode.HALF_UP)
        .longValueExact();
  }
}
