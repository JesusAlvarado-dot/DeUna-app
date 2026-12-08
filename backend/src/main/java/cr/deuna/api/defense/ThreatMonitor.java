package cr.deuna.api.defense;

import cr.deuna.api.config.DeunaProperties;
import cr.deuna.api.defense.ThreatKind.Severity;
import jakarta.servlet.http.HttpServletRequest;
import java.sql.Timestamp;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

/**
 * Corazón de la defensa activa: registra eventos de seguridad, suma puntos de sospecha por IP y
 * bloquea las IPs que pasan el umbral, cada vez por más tiempo si reinciden (1 h, 6 h, 24 h, 7
 * días).
 *
 * <p>Los bloqueos viven en memoria (para no consultar la base en cada solicitud) y en {@code
 * ip_blocks} (para sobrevivir a un reinicio). Nada de esto puede romper una solicitud: si la base
 * falla, se registra en el log y se sigue.
 */
@Service
public class ThreatMonitor {

  private static final Logger log = LoggerFactory.getLogger(ThreatMonitor.class);

  static final List<Duration> ESCALATION =
      List.of(Duration.ofHours(1), Duration.ofHours(6), Duration.ofHours(24), Duration.ofDays(7));

  /** Un mismo tipo de evento desde la misma IP se guarda como mucho una vez por minuto. */
  private static final long LOG_EVERY_SECONDS = 60;

  private static final DateTimeFormatter WHEN =
      DateTimeFormatter.ofPattern("d MMM yyyy, h:mm a", Locale.forLanguageTag("es-CR"))
          .withZone(ZoneId.of("America/Costa_Rica"));

  private record Score(long windowStart, int points) {}

  private final Map<String, Score> scores = new ConcurrentHashMap<>();
  private final Map<String, Instant> blocked = new ConcurrentHashMap<>();
  private final Map<String, Long> lastLogged = new ConcurrentHashMap<>();

  private final JdbcClient jdbc;
  private final SecurityAlerts alerts;
  private final DeunaProperties.Defense config;
  private final Set<String> trusted;
  private final Clock clock;

  public ThreatMonitor(
      JdbcClient jdbc, SecurityAlerts alerts, DeunaProperties properties, Clock clock) {
    this.jdbc = jdbc;
    this.alerts = alerts;
    this.config = properties.defense();
    this.trusted =
        Set.copyOf(
            config.trustedIpsOrEmpty().stream().map(String::trim).filter(s -> !s.isEmpty()).toList());
    this.clock = clock;
  }

  public boolean enabled() {
    return config.enabled();
  }

  public boolean isTrusted(String ip) {
    return trusted.contains(ip);
  }

  // ---------- Reportar ----------

  public void report(HttpServletRequest request, ThreatKind kind, UUID userId, String detail) {
    report(ClientIp.of(request), request.getMethod(), request.getRequestURI(), kind, userId, detail);
  }

  public void report(
      String ip, String method, String path, ThreatKind kind, UUID userId, String detail) {
    if (!config.enabled()) {
      return;
    }
    Instant now = clock.instant();
    if (kind.severity().compareTo(Severity.HIGH) >= 0) {
      log.warn("Seguridad [{}] {} desde {} en {} {}", kind.severity(), kind, ip, method, path);
    } else {
      log.info("Seguridad [{}] {} desde {} en {} {}", kind.severity(), kind, ip, method, path);
    }
    if (shouldStore(ip, kind, now)) {
      store(now, kind, ip, method, path, userId, detail);
    }
    if (kind.points() > 0 && !isTrusted(ip) && addPoints(ip, kind.points(), now)) {
      block(ip, kind.label(), now);
    } else if (kind.severity() == Severity.CRITICAL) {
      alerts.send(
          kind.label() + " activada",
          "Desde la IP " + ip + " se intentó " + method + " " + truncate(path, 120) + ".",
          isTrusted(ip)
              ? "La IP está en la lista de confianza, así que no se bloqueó."
              : "La IP ya estaba bloqueada.");
    }
  }

  private boolean shouldStore(String ip, ThreatKind kind, Instant now) {
    if (kind.severity() == Severity.CRITICAL || kind == ThreatKind.IP_BLOCKED) {
      return true;
    }
    long second = now.getEpochSecond();
    Long previous = lastLogged.put(ip + "|" + kind, second);
    return previous == null || second - previous >= LOG_EVERY_SECONDS;
  }

  /** Suma puntos dentro de la ventana; devuelve true si la IP acaba de pasar el umbral. */
  private boolean addPoints(String ip, int points, Instant now) {
    long second = now.getEpochSecond();
    long window = config.strikeWindowMinutes() * 60L;
    Score score =
        scores.merge(
            ip,
            new Score(second, points),
            (old, add) ->
                second - old.windowStart() >= window
                    ? add
                    : new Score(old.windowStart(), old.points() + add.points()));
    return score.points() >= config.banThreshold() && !isBlocked(ip);
  }

  private void store(
      Instant now,
      ThreatKind kind,
      String ip,
      String method,
      String path,
      UUID userId,
      String detail) {
    try {
      jdbc.sql(
              """
              INSERT INTO security_events (occurred_at, kind, severity, ip, method, path, user_id, detail)
              VALUES (:at, :kind, :severity, :ip, :method, :path, :userId, :detail)
              """)
          .param("at", Timestamp.from(now))
          .param("kind", kind.name())
          .param("severity", kind.severity().name())
          .param("ip", ip)
          .param("method", truncate(method, 10))
          .param("path", truncate(path, 300))
          .param("userId", userId)
          .param("detail", truncate(detail, 500))
          .update();
    } catch (RuntimeException e) {
      log.error("No se pudo guardar el evento de seguridad {}: {}", kind, e.getMessage());
    }
  }

  // ---------- Bloqueos ----------

  public boolean isBlocked(String ip) {
    Instant until = blocked.get(ip);
    if (until == null) {
      return false;
    }
    if (!clock.instant().isBefore(until)) {
      blocked.remove(ip, until);
      return false;
    }
    return true;
  }

  public Instant blockedUntil(String ip) {
    return isBlocked(ip) ? blocked.get(ip) : null;
  }

  /** Bloquea la IP; la duración crece con cada reincidencia. */
  public Instant block(String ip, String reason, Instant now) {
    int previous =
        safely(
            () ->
                jdbc.sql("SELECT times_blocked FROM ip_blocks WHERE ip = :ip")
                    .param("ip", ip)
                    .query(Integer.class)
                    .optional()
                    .orElse(0),
            0);
    Duration duration = ESCALATION.get(Math.min(previous, ESCALATION.size() - 1));
    Instant until = now.plus(duration);
    blocked.put(ip, until);
    scores.remove(ip);
    safely(
        () ->
            jdbc.sql(
                    """
                    INSERT INTO ip_blocks (ip, blocked_until, reason, times_blocked, created_at, updated_at)
                    VALUES (:ip, :until, :reason, 1, :now, :now)
                    ON CONFLICT (ip) DO UPDATE SET blocked_until = EXCLUDED.blocked_until,
                        reason = EXCLUDED.reason, times_blocked = ip_blocks.times_blocked + 1,
                        updated_at = EXCLUDED.updated_at
                    """)
                .param("ip", ip)
                .param("until", Timestamp.from(until))
                .param("reason", truncate(reason, 200))
                .param("now", Timestamp.from(now))
                .update(),
        0);
    String detail =
        "Bloqueada hasta "
            + WHEN.format(until)
            + " (vez "
            + (previous + 1)
            + "). Motivo: "
            + reason;
    store(now, ThreatKind.IP_BLOCKED, ip, null, null, null, detail);
    log.warn("Seguridad: IP {} bloqueada hasta {} ({})", ip, until, reason);
    alerts.send(
        "IP bloqueada",
        "Bloqueamos la IP " + ip + " por: " + reason + ".",
        "Queda bloqueada hasta el " + WHEN.format(until) + " (es la vez " + (previous + 1) + ").");
    return until;
  }

  public void unblock(String ip) {
    blocked.remove(ip);
    scores.remove(ip);
    jdbc.sql("UPDATE ip_blocks SET blocked_until = :now, updated_at = :now WHERE ip = :ip")
        .param("now", Timestamp.from(clock.instant()))
        .param("ip", ip)
        .update();
    log.info("Seguridad: IP {} desbloqueada por la administración", ip);
  }

  /** Al arrancar se recuperan los bloqueos vigentes (un reinicio no libera a nadie). */
  @EventListener(ApplicationReadyEvent.class)
  public void loadActiveBlocks() {
    safely(
        () -> {
          jdbc.sql("SELECT ip, blocked_until FROM ip_blocks WHERE blocked_until > :now")
              .param("now", Timestamp.from(clock.instant()))
              .query(
                  (rs, i) -> {
                    blocked.put(
                        rs.getString("ip"),
                        rs.getObject("blocked_until", OffsetDateTime.class).toInstant());
                    return null;
                  })
              .list();
          return 0;
        },
        0);
  }

  // ---------- Limpieza ----------

  /** Olvida puntajes viejos y borra lo que pasó el plazo de retención (Ley 8968: lo necesario). */
  @Scheduled(fixedDelayString = "PT1H", initialDelayString = "PT5M")
  public void purge() {
    Instant now = clock.instant();
    long window = config.strikeWindowMinutes() * 60L;
    scores.values().removeIf(s -> now.getEpochSecond() - s.windowStart() >= window);
    lastLogged.values().removeIf(t -> now.getEpochSecond() - t >= LOG_EVERY_SECONDS);
    blocked.values().removeIf(until -> !now.isBefore(until));
    Timestamp cutoff = Timestamp.from(now.minus(Duration.ofDays(config.eventRetentionDays())));
    safely(
        () ->
            jdbc.sql("DELETE FROM security_events WHERE occurred_at < :cutoff")
                    .param("cutoff", cutoff)
                    .update()
                + jdbc.sql("DELETE FROM ip_blocks WHERE blocked_until < :cutoff")
                    .param("cutoff", cutoff)
                    .update()
                + jdbc.sql("DELETE FROM login_attempts WHERE last_failure_at < :day")
                    .param("day", Timestamp.from(now.minus(Duration.ofDays(1))))
                    .update(),
        0);
  }

  private static <T> T safely(java.util.function.Supplier<T> action, T fallback) {
    try {
      return action.get();
    } catch (RuntimeException e) {
      log.error("Defensa: falló una operación en la base: {}", e.getMessage());
      return fallback;
    }
  }

  static String truncate(String value, int max) {
    if (value == null) {
      return null;
    }
    return value.length() > max ? value.substring(0, max) : value;
  }
}
