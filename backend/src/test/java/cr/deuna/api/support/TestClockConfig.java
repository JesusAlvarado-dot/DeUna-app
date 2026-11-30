package cr.deuna.api.support;

import cr.deuna.api.config.TimeConfig;
import java.time.Instant;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;

@TestConfiguration
public class TestClockConfig {

  /** Lunes 7 de enero de 2030, 08:00 en Costa Rica (14:00 UTC). */
  public static final Instant MONDAY_8AM = Instant.parse("2030-01-07T14:00:00Z");

  @Bean
  @Primary
  public MutableClock testClock() {
    return new MutableClock(MONDAY_8AM, TimeConfig.COSTA_RICA);
  }
}
