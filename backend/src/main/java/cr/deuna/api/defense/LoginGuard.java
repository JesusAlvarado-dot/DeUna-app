package cr.deuna.api.defense;

import cr.deuna.api.config.DeunaProperties;
import cr.deuna.api.shared.ApiException;
import cr.deuna.api.users.User;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.sql.Timestamp;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.HexFormat;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * Bloqueo por correo tras varias contraseñas incorrectas seguidas.
 *
 * <p>Complementa el límite por IP: frena a quien prueba claves contra una misma cuenta desde
 * muchas IPs. Cuenta por el hash del correo, exista o no la cuenta, así que la respuesta es la
 * misma para todos los correos y no sirve para averiguar cuáles están registrados.
 *
 * <p>El primer bloqueo dura {@code login-lock-minutes} (15); cada tanda de fallos más lo duplica,
 * hasta 24 h. Un acceso correcto o restablecer la contraseña lo limpia.
 *
 * <p>El fallo se guarda en una transacción aparte: queda registrado aunque la operación que lo
 * llamó termine en error y se deshaga.
 */
@Component
public class LoginGuard {

  private static final Duration MAX_LOCK = Duration.ofHours(24);
  private static final Duration FORGET_AFTER = Duration.ofHours(24);

  private final JdbcClient jdbc;
  private final DeunaProperties.Defense config;
  private final Clock clock;

  public LoginGuard(JdbcClient jdbc, DeunaProperties properties, Clock clock) {
    this.jdbc = jdbc;
    this.config = properties.defense();
    this.clock = clock;
  }

  /** Falla con 429 si el correo está bloqueado. */
  public void assertNotLocked(String email) {
    if (!config.enabled()) {
      return;
    }
    Instant now = clock.instant();
    jdbc.sql("SELECT locked_until FROM login_attempts WHERE email_hash = :h")
        .param("h", hash(email))
        .query((rs, i) -> rs.getObject(1, OffsetDateTime.class))
        .optional()
        .filter(until -> until != null && now.isBefore(until.toInstant()))
        .ifPresent(
            until -> {
              long minutes =
                  Math.max(1, Duration.between(now, until.toInstant()).toMinutes() + 1);
              throw new ApiException(
                  HttpStatus.TOO_MANY_REQUESTS,
                  "ACCOUNT_LOCKED",
                  "Hubo demasiados intentos fallidos con este correo. Esperá "
                      + minutes
                      + " minuto(s) o restablecé tu contraseña.");
            });
  }

  /** Registra un fallo; devuelve true si con este el correo quedó bloqueado. */
  @Transactional(propagation = Propagation.REQUIRES_NEW)
  public boolean recordFailure(String email) {
    if (!config.enabled()) {
      return false;
    }
    Instant now = clock.instant();
    int failures =
        jdbc.sql(
                """
                INSERT INTO login_attempts (email_hash, failures, last_failure_at)
                VALUES (:h, 1, :now)
                ON CONFLICT (email_hash) DO UPDATE SET
                    failures = CASE WHEN login_attempts.last_failure_at < :forget THEN 1
                                    ELSE login_attempts.failures + 1 END,
                    last_failure_at = EXCLUDED.last_failure_at
                RETURNING failures
                """)
            .param("h", hash(email))
            .param("now", Timestamp.from(now))
            .param("forget", Timestamp.from(now.minus(FORGET_AFTER)))
            .query(Integer.class)
            .single();
    int max = config.loginMaxFailures();
    if (failures < max || failures % max != 0) {
      return false;
    }
    Duration lock = Duration.ofMinutes(config.loginLockMinutes());
    for (int round = failures / max; round > 1 && lock.compareTo(MAX_LOCK) < 0; round--) {
      lock = lock.multipliedBy(2);
    }
    if (lock.compareTo(MAX_LOCK) > 0) {
      lock = MAX_LOCK;
    }
    jdbc.sql("UPDATE login_attempts SET locked_until = :until WHERE email_hash = :h")
        .param("until", Timestamp.from(now.plus(lock)))
        .param("h", hash(email))
        .update();
    return true;
  }

  /** Acceso correcto o clave restablecida: se olvidan los fallos. */
  public void clear(String email) {
    jdbc.sql("DELETE FROM login_attempts WHERE email_hash = :h").param("h", hash(email)).update();
  }

  static String hash(String email) {
    try {
      byte[] digest =
          MessageDigest.getInstance("SHA-256")
              .digest(User.normalizeEmail(email == null ? "" : email).getBytes(StandardCharsets.UTF_8));
      return HexFormat.of().formatHex(digest);
    } catch (NoSuchAlgorithmException e) {
      throw new IllegalStateException(e);
    }
  }
}
