package cr.deuna.api.bookings;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import cr.deuna.api.shared.ApiException;
import java.time.Duration;
import java.time.Instant;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class BookingTest {

  private static final Instant NOW = Instant.parse("2030-01-07T14:00:00Z");
  private static final Instant START = NOW.plus(Duration.ofHours(2));

  private static Booking held() {
    return Booking.hold(
        UUID.randomUUID(),
        UUID.randomUUID(),
        UUID.randomUUID(),
        UUID.randomUUID(),
        "Corte",
        "Kevin",
        4000,
        30,
        START,
        Duration.ofMinutes(10),
        NOW);
  }

  private static String code(Runnable action) {
    try {
      action.run();
      return null;
    } catch (ApiException e) {
      return e.code();
    }
  }

  @Test
  void laRetencionDuraDiezMinutosYCalculaElFin() {
    Booking booking = held();

    assertThat(booking.getStatus()).isEqualTo(BookingStatus.HELD);
    assertThat(booking.getHoldExpiresAt()).isEqualTo(NOW.plus(Duration.ofMinutes(10)));
    assertThat(booking.getEndsAt()).isEqualTo(START.plus(Duration.ofMinutes(30)));
    assertThat(booking.isHoldActive(NOW.plus(Duration.ofMinutes(9)))).isTrue();
    assertThat(booking.isHoldActive(NOW.plus(Duration.ofMinutes(10)))).isFalse();
  }

  @Test
  void confirmarDentroDelTiempoPasaAPendiente() {
    Booking booking = held();

    booking.confirm("  Sin prisa  ", NOW.plus(Duration.ofMinutes(5)));

    assertThat(booking.getStatus()).isEqualTo(BookingStatus.PENDING);
    assertThat(booking.getHoldExpiresAt()).isNull();
    assertThat(booking.getNotes()).isEqualTo("Sin prisa");
  }

  @Test
  void confirmarTardeFallaConHoldExpired() {
    Booking booking = held();

    assertThat(code(() -> booking.confirm(null, NOW.plus(Duration.ofMinutes(10)))))
        .isEqualTo("HOLD_EXPIRED");
    assertThat(booking.getStatus()).isEqualTo(BookingStatus.EXPIRED);
  }

  @Test
  void soltarLaRetencionLaDejaVencida() {
    Booking booking = held();

    booking.release(NOW);

    assertThat(booking.getStatus()).isEqualTo(BookingStatus.EXPIRED);
  }

  @Test
  void cicloCompletoDelNegocio() {
    Booking booking = held();
    booking.confirm(null, NOW);
    booking.accept(NOW);
    assertThat(booking.getStatus()).isEqualTo(BookingStatus.CONFIRMED);

    assertThat(code(() -> booking.complete(NOW))).isEqualTo("TOO_EARLY");
    booking.complete(START.plus(Duration.ofMinutes(31)));
    assertThat(booking.getStatus()).isEqualTo(BookingStatus.COMPLETED);
  }

  @Test
  void noSePuedeAceptarDosVecesNiCancelarUnaCitaQueYaEmpezo() {
    Booking booking = held();
    booking.confirm(null, NOW);
    booking.accept(NOW);

    assertThat(code(() -> booking.accept(NOW))).isEqualTo("INVALID_STATUS");
    assertThat(booking.canBeCancelledBy(START)).isFalse();
    assertThat(code(() -> booking.cancel(START))).isEqualTo("TOO_LATE");

    booking.cancel(NOW);
    assertThat(booking.getStatus()).isEqualTo(BookingStatus.CANCELLED);
  }

  @Test
  void rechazarSoloDesdePendiente() {
    Booking booking = held();
    assertThat(code(() -> booking.reject(NOW))).isEqualTo("INVALID_STATUS");

    booking.confirm(null, NOW);
    booking.reject(NOW);
    assertThat(booking.getStatus()).isEqualTo(BookingStatus.REJECTED);
  }

  @Test
  void withStatusNoPermiteCrearRetenciones() {
    assertThatThrownBy(
            () ->
                Booking.withStatus(
                    UUID.randomUUID(),
                    UUID.randomUUID(),
                    UUID.randomUUID(),
                    UUID.randomUUID(),
                    "Corte",
                    "Kevin",
                    4000,
                    30,
                    START,
                    BookingStatus.HELD,
                    NOW))
        .isInstanceOf(IllegalArgumentException.class);
  }
}
