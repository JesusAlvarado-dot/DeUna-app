package cr.deuna.api.defense;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.sql.Timestamp;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Panel de seguridad para la administración (la ruta /api/v1/admin exige rol ADMIN). */
@RestController
@RequestMapping("/api/v1/admin/security")
public class DefenseController {

  private final JdbcClient jdbc;
  private final ThreatMonitor monitor;
  private final Clock clock;

  public DefenseController(JdbcClient jdbc, ThreatMonitor monitor, Clock clock) {
    this.jdbc = jdbc;
    this.monitor = monitor;
    this.clock = clock;
  }

  public record EventRow(
      long id,
      Instant occurredAt,
      String kind,
      String label,
      String severity,
      String ip,
      String method,
      String path,
      UUID userId,
      String detail) {}

  public record BlockRow(String ip, Instant blockedUntil, String reason, int timesBlocked) {}

  public record Overview(
      boolean enabled,
      List<BlockRow> blocked,
      Map<String, Integer> last24h,
      List<EventRow> events) {}

  public record IpRequest(
      @NotBlank @Size(max = 64) @Pattern(regexp = "^[0-9a-fA-F.:]+$", message = "IP no válida.")
          String ip,
      @Size(max = 200) String reason) {}

  @GetMapping
  public Overview overview() {
    Timestamp now = Timestamp.from(clock.instant());
    var blocked =
        jdbc.sql(
                """
                SELECT ip, blocked_until, reason, times_blocked FROM ip_blocks
                WHERE blocked_until > :now ORDER BY blocked_until DESC
                """)
            .param("now", now)
            .query(
                (rs, i) ->
                    new BlockRow(
                        rs.getString("ip"),
                        rs.getObject("blocked_until", OffsetDateTime.class).toInstant(),
                        rs.getString("reason"),
                        rs.getInt("times_blocked")))
            .list();
    Map<String, Integer> counts = new LinkedHashMap<>();
    jdbc.sql(
            """
            SELECT kind, count(*) FROM security_events WHERE occurred_at > :since
            GROUP BY kind ORDER BY count(*) DESC
            """)
        .param("since", Timestamp.from(clock.instant().minus(Duration.ofDays(1))))
        .query(
            (rs, i) -> {
              counts.put(rs.getString(1), rs.getInt(2));
              return null;
            })
        .list();
    var events =
        jdbc.sql(
                """
                SELECT id, occurred_at, kind, severity, ip, method, path, user_id, detail
                FROM security_events ORDER BY occurred_at DESC, id DESC LIMIT 150
                """)
            .query(
                (rs, i) ->
                    new EventRow(
                        rs.getLong("id"),
                        rs.getObject("occurred_at", OffsetDateTime.class).toInstant(),
                        rs.getString("kind"),
                        label(rs.getString("kind")),
                        rs.getString("severity"),
                        rs.getString("ip"),
                        rs.getString("method"),
                        rs.getString("path"),
                        rs.getObject("user_id", UUID.class),
                        rs.getString("detail")))
            .list();
    return new Overview(monitor.enabled(), blocked, counts, events);
  }

  @PostMapping("/block")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void block(@Valid @RequestBody IpRequest request) {
    String reason =
        request.reason() == null || request.reason().isBlank()
            ? "Bloqueo manual de la administración"
            : "Manual: " + request.reason().trim();
    monitor.block(request.ip(), reason, clock.instant());
  }

  @PostMapping("/unblock")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void unblock(@Valid @RequestBody IpRequest request) {
    monitor.unblock(request.ip());
  }

  private static String label(String kind) {
    try {
      return ThreatKind.valueOf(kind).label();
    } catch (IllegalArgumentException e) {
      return kind;
    }
  }
}
