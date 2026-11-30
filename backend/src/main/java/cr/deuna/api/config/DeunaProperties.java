package cr.deuna.api.config;

import java.util.List;
import org.springframework.boot.context.properties.ConfigurationProperties;

/** Configuración propia de DEUNA (prefijo {@code deuna} en application.yml). */
@ConfigurationProperties("deuna")
public record DeunaProperties(
    String timezone,
    String currency,
    Booking booking,
    Security security,
    Cors cors,
    Demo demo,
    EmbeddedDb embeddedDb) {

  public record Booking(
      int holdMinutes, int slotStepMinutes, int minLeadMinutes, int maxDaysAhead) {}

  public record Security(String jwtSecret, int jwtTtlHours, boolean allowEphemeralJwtSecret) {}

  public record Cors(List<String> allowedOriginPatterns) {}

  public record Demo(boolean enabled, String password) {}

  public record EmbeddedDb(boolean enabled, int port, String dataDir, boolean persistent) {}
}
