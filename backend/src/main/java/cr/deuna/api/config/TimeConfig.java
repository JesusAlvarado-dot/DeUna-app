package cr.deuna.api.config;

import java.time.Clock;
import java.time.ZoneId;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * Reloj único de la aplicación, en hora de Costa Rica.
 *
 * <p>Todo código que necesite "ahora" debe inyectar {@link Clock} en vez de llamar a
 * {@code LocalDateTime.now()}: así las pruebas pueden fijar el tiempo y no dependemos
 * de la zona horaria del servidor.
 */
@Configuration
public class TimeConfig {

  public static final ZoneId COSTA_RICA = ZoneId.of("America/Costa_Rica");

  @Bean
  public Clock clock() {
    return Clock.system(COSTA_RICA);
  }
}
