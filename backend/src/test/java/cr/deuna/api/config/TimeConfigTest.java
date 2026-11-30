package cr.deuna.api.config;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import org.junit.jupiter.api.Test;

class TimeConfigTest {

  @Test
  void elRelojUsaLaZonaDeCostaRica() {
    Clock clock = new TimeConfig().clock();

    assertThat(clock.getZone()).isEqualTo(TimeConfig.COSTA_RICA);
  }

  @Test
  void costaRicaEsUtcMenosSeisTodoElAnio() {
    // Costa Rica no tiene horario de verano: el desfase es fijo en enero y en julio.
    var enero = Instant.parse("2026-01-15T12:00:00Z");
    var julio = Instant.parse("2026-07-15T12:00:00Z");

    assertThat(TimeConfig.COSTA_RICA.getRules().getOffset(enero)).isEqualTo(ZoneOffset.ofHours(-6));
    assertThat(TimeConfig.COSTA_RICA.getRules().getOffset(julio)).isEqualTo(ZoneOffset.ofHours(-6));
  }
}
