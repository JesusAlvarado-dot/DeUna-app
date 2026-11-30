package cr.deuna.api.support;

import cr.deuna.api.config.TimeConfig;
import cr.deuna.api.email.EmailSender;
import java.time.Instant;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;

/** Reloj controlable y correos en memoria para las pruebas de integración. */
@TestConfiguration
public class TestClockConfig {

  /** Lunes 7 de enero de 2030, 08:00 en Costa Rica (14:00 UTC). */
  public static final Instant MONDAY_8AM = Instant.parse("2030-01-07T14:00:00Z");

  @Bean
  @Primary
  public MutableClock testClock() {
    return new MutableClock(MONDAY_8AM, TimeConfig.COSTA_RICA);
  }

  @Bean
  @Primary
  public RecordingEmailSender recordingEmailSender() {
    return new RecordingEmailSender();
  }

  /** Alias para inyectar por la interfaz si hiciera falta. */
  public static EmailSender asSender(RecordingEmailSender sender) {
    return sender;
  }
}
