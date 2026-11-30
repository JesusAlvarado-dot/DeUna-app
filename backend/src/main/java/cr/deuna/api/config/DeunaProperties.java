package cr.deuna.api.config;

import java.util.List;
import org.springframework.boot.context.properties.ConfigurationProperties;

/** Configuración propia de DEUNA (prefijo {@code deuna} en application.yml). */
@ConfigurationProperties("deuna")
public record DeunaProperties(
    String timezone,
    String currency,
    /** URL pública de la app (para los enlaces de los correos), p. ej. https://deuna.cr */
    String appUrl,
    /** URL pública de la API (para las fotos guardadas localmente en desarrollo). */
    String publicApiUrl,
    String bootstrapAdminEmail,
    Booking booking,
    Security security,
    Cors cors,
    RateLimit rateLimit,
    Email email,
    Storage storage,
    Demo demo,
    EmbeddedDb embeddedDb) {

  public record Booking(
      int holdMinutes,
      int slotStepMinutes,
      int minLeadMinutes,
      int maxDaysAhead,
      boolean requireVerifiedEmail,
      int maxActiveWaitlist) {}

  public record Security(String jwtSecret, int jwtTtlHours, boolean allowEphemeralJwtSecret) {}

  public record Cors(List<String> allowedOriginPatterns) {}

  /** Intentos permitidos por IP y ruta en cada ventana (acceso, registro, recuperación). */
  public record RateLimit(int authRequests, int windowSeconds) {}

  /** provider: log (desarrollo, solo registra) | brevo */
  public record Email(String provider, String fromEmail, String fromName, String brevoApiKey) {}

  /** provider: local (desarrollo) | cloudinary */
  public record Storage(
      String provider,
      String localDir,
      String cloudinaryCloudName,
      String cloudinaryApiKey,
      String cloudinaryApiSecret,
      int maxPhotosPerBusiness) {}

  public record Demo(boolean enabled, String password) {}

  public record EmbeddedDb(boolean enabled, int port, String dataDir, boolean persistent) {}
}
