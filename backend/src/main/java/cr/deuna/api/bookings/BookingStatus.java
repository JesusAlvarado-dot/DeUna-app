package cr.deuna.api.bookings;

import java.util.EnumSet;
import java.util.Set;

/**
 * Ciclo de vida de una reserva.
 *
 * <pre>
 * HELD ──confirma cliente──▶ PENDING ──acepta negocio──▶ CONFIRMED ──completa──▶ COMPLETED
 *  │ (vence a los 10 min)      │ rechaza                    │ cancela
 *  ▼                           ▼                            ▼
 * EXPIRED / CANCELLED        REJECTED                    CANCELLED
 * </pre>
 */
public enum BookingStatus {
  /** Espacio congelado mientras el cliente confirma; vence en {@code hold_expires_at}. */
  HELD,
  /** Confirmada por el cliente, esperando que el negocio la acepte. */
  PENDING,
  CONFIRMED,
  COMPLETED,
  CANCELLED,
  REJECTED,
  EXPIRED,
  /** El cliente no llegó. No genera comisión ni subsidio. */
  NO_SHOW;

  /** Estados que ocupan el espacio sin importar la hora (HELD depende de su vencimiento). */
  public static final Set<BookingStatus> OCCUPYING = EnumSet.of(PENDING, CONFIRMED, COMPLETED, NO_SHOW);

  public static final Set<BookingStatus> UPCOMING = EnumSet.of(HELD, PENDING, CONFIRMED);
}
