package cr.deuna.api.notifications;

import cr.deuna.api.config.DeunaProperties;
import cr.deuna.api.email.EmailOutbox;
import cr.deuna.api.email.EmailTemplates;
import cr.deuna.api.users.User;
import cr.deuna.api.users.UserRepository;
import java.time.Clock;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Avisa a una persona: siempre en la app y, si se pide, también por correo (después de
 * confirmar la transacción). Notificaciones push (FCM) quedan pendientes: requieren un
 * proyecto de Firebase.
 */
@Service
public class NotificationService {

  private final JdbcClient jdbc;
  private final UserRepository users;
  private final EmailOutbox outbox;
  private final DeunaProperties properties;
  private final Clock clock;

  public NotificationService(
      JdbcClient jdbc,
      UserRepository users,
      EmailOutbox outbox,
      DeunaProperties properties,
      Clock clock) {
    this.jdbc = jdbc;
    this.users = users;
    this.outbox = outbox;
    this.properties = properties;
    this.clock = clock;
  }

  public enum Channel {
    IN_APP,
    IN_APP_AND_EMAIL
  }

  @Transactional
  public void notify(
      UUID userId, String type, String title, String body, String link, Channel channel) {
    User user = users.findById(userId).orElse(null);
    if (user == null || user.isDeleted()) {
      return;
    }
    jdbc.sql(
            """
            INSERT INTO notifications (id, user_id, type, title, body, link, created_at)
            VALUES (:id, :user, :type, :title, :body, :link, :now)
            """)
        .param("id", UUID.randomUUID())
        .param("user", userId)
        .param("type", type)
        .param("title", truncate(title, 160))
        .param("body", truncate(body, 500))
        .param("link", link)
        .param("now", OffsetDateTime.ofInstant(clock.instant(), java.time.ZoneOffset.UTC))
        .update();
    if (channel == Channel.IN_APP_AND_EMAIL) {
      outbox.enqueue(
          EmailTemplates.build(
              user.getEmail(),
              user.getFullName(),
              title,
              title,
              link == null ? null : "Ver en DEUNA",
              link == null ? null : properties.appUrl() + link,
              body));
    }
  }

  public record Item(
      UUID id, String type, String title, String body, String link, boolean read, Instant createdAt) {}

  @Transactional(readOnly = true)
  public List<Item> latest(UUID userId) {
    return jdbc.sql(
            """
            SELECT id, type, title, body, link, read_at IS NOT NULL AS read, created_at
            FROM notifications WHERE user_id = :u ORDER BY created_at DESC LIMIT 50
            """)
        .param("u", userId)
        .query(
            (rs, i) ->
                new Item(
                    rs.getObject("id", UUID.class),
                    rs.getString("type"),
                    rs.getString("title"),
                    rs.getString("body"),
                    rs.getString("link"),
                    rs.getBoolean("read"),
                    rs.getObject("created_at", OffsetDateTime.class).toInstant()))
        .list();
  }

  @Transactional(readOnly = true)
  public long unread(UUID userId) {
    return jdbc.sql("SELECT count(*) FROM notifications WHERE user_id = :u AND read_at IS NULL")
        .param("u", userId)
        .query(Long.class)
        .single();
  }

  @Transactional
  public void markAllRead(UUID userId) {
    jdbc.sql("UPDATE notifications SET read_at = :now WHERE user_id = :u AND read_at IS NULL")
        .param("u", userId)
        .param("now", OffsetDateTime.ofInstant(clock.instant(), java.time.ZoneOffset.UTC))
        .update();
  }

  private static String truncate(String value, int max) {
    return value.length() <= max ? value : value.substring(0, max - 1) + "…";
  }
}
