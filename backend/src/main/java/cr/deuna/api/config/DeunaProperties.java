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
    EmbeddedDb embeddedDb,
    Legal legal,
    Defense defense) {

  public record Booking(
      int holdMinutes,
      int slotStepMinutes,
      int minLeadMinutes,
      int maxDaysAhead,
      boolean requireVerifiedEmail,
      int maxActiveWaitlist) {}

  /** adminJwtTtlHours: las sesiones de administración duran menos (más poder, menos ventana). */
  public record Security(
      String jwtSecret, int jwtTtlHours, int adminJwtTtlHours, boolean allowEphemeralJwtSecret) {}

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

  /**
   * Titular de DEUNA que aparece en los textos legales: razón social, cédula física o jurídica,
   * domicilio y correo para ejercer derechos sobre los datos personales.
   */
  public record Legal(String holderName, String holderId, String address, String contactEmail) {

    public boolean isComplete() {
      return notBlank(holderName) && notBlank(holderId) && notBlank(address);
    }

    private static boolean notBlank(String s) {
      return s != null && !s.isBlank();
    }
  }

  /**
   * Defensa activa (ver docs/seguridad.md).
   *
   * @param trustedIps IPs que nunca se bloquean (la del equipo de DEUNA); sus eventos sí se
   *     registran. Sin esto, quien administra podría quedar afuera del panel.
   * @param banThreshold puntos de sospecha que bloquean una IP dentro de la ventana.
   * @param strikeWindowMinutes ventana en la que se suman los puntos de una IP.
   * @param loginMaxFailures intentos fallidos seguidos con un mismo correo antes de bloquearlo.
   * @param loginLockMinutes primer bloqueo del correo; se duplica si sigue fallando (máx. 24 h).
   * @param eventRetentionDays días que se guardan los eventos de seguridad.
   * @param alertMinutes como mucho un correo de alerta a la administración cada tantos minutos.
   */
  public record Defense(
      boolean enabled,
      List<String> trustedIps,
      int banThreshold,
      int strikeWindowMinutes,
      int loginMaxFailures,
      int loginLockMinutes,
      int eventRetentionDays,
      int alertMinutes) {

    public List<String> trustedIpsOrEmpty() {
      return trustedIps == null ? List.of() : trustedIps;
    }
  }

  public record EmbeddedDb(boolean enabled, int port, String dataDir, boolean persistent) {}
}
