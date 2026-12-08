package cr.deuna.api.defense;

import cr.deuna.api.config.DeunaProperties;
import cr.deuna.api.email.EmailOutbox;
import cr.deuna.api.email.EmailTemplates;
import java.time.Clock;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicLong;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/**
 * Avisa por correo a la administración cuando algo grave pasa (IP bloqueada, trampa activada).
 *
 * <p>Como mucho un correo cada {@code deuna.defense.alert-minutes}: durante un ataque no se llena
 * la bandeja (ni se gasta el cupo de Brevo). Lo que no se avisó queda en el panel de seguridad.
 */
@Component
public class SecurityAlerts {

  private static final Logger log = LoggerFactory.getLogger(SecurityAlerts.class);
  private static final long NEVER = Long.MIN_VALUE;

  private final JdbcClient jdbc;
  private final EmailOutbox outbox;
  private final DeunaProperties properties;
  private final Clock clock;
  private final AtomicLong lastSentAt = new AtomicLong(NEVER);
  private final AtomicInteger suppressed = new AtomicInteger();

  public SecurityAlerts(
      JdbcClient jdbc, EmailOutbox outbox, DeunaProperties properties, Clock clock) {
    this.jdbc = jdbc;
    this.outbox = outbox;
    this.properties = properties;
    this.clock = clock;
  }

  public void send(String title, String... details) {
    long now = clock.instant().getEpochSecond();
    long gap = properties.defense().alertMinutes() * 60L;
    long last = lastSentAt.get();
    if ((last != NEVER && now - last < gap) || !lastSentAt.compareAndSet(last, now)) {
      suppressed.incrementAndGet();
      return;
    }
    int skipped = suppressed.getAndSet(0);
    List<String> paragraphs = new ArrayList<>(List.of(details));
    if (skipped > 0) {
      paragraphs.add(
          "Además hubo "
              + skipped
              + " alerta(s) más desde el último correo. Están todas en el panel.");
    }
    paragraphs.add(
        "No hace falta que hagas nada si la IP ya quedó bloqueada. Si ves algo raro (por ejemplo,"
            + " un acceso a una cuenta real), cambiá esa contraseña y revisá docs/seguridad.md.");
    try {
      var admins =
          jdbc.sql(
                  "SELECT email, full_name FROM users WHERE role = 'ADMIN' AND deleted_at IS NULL")
              .query((rs, i) -> new String[] {rs.getString(1), rs.getString(2)})
              .list();
      for (String[] admin : admins) {
        outbox.enqueue(
            EmailTemplates.build(
                admin[0],
                admin[1],
                "Alerta de seguridad en DEUNA: " + title,
                title,
                "Abrir el panel de seguridad",
                properties.appUrl() + "/admin/seguridad",
                paragraphs.toArray(String[]::new)));
      }
    } catch (RuntimeException e) {
      log.error("No se pudo enviar la alerta de seguridad: {}", e.getMessage());
    }
  }
}
