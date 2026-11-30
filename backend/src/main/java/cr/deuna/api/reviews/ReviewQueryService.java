package cr.deuna.api.reviews;

import cr.deuna.api.users.User;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Lectura de reseñas verificadas (cada una viene de una reserva completada). */
@Service
public class ReviewQueryService {

  private final JdbcClient jdbc;

  public ReviewQueryService(JdbcClient jdbc) {
    this.jdbc = jdbc;
  }

  /** {@code authorName} es solo nombre + inicial: nunca correo ni nombre completo. */
  public record ReviewItem(
      UUID id,
      int rating,
      String comment,
      String authorName,
      String staffName,
      String serviceName,
      Instant createdAt,
      boolean verified) {}

  public record ReviewPage(
      List<ReviewItem> items,
      int page,
      int size,
      long totalElements,
      Double average,
      Map<Integer, Long> distribution) {}

  @Transactional(readOnly = true)
  public ReviewPage page(UUID businessId, int page, int size) {
    int safeSize = Math.clamp(size, 1, 50);
    int safePage = Math.max(page, 0);
    List<ReviewItem> items =
        jdbc.sql(
                """
                SELECT r.id, r.rating, r.comment, r.created_at, u.full_name,
                       bk.staff_name, bk.service_name
                  FROM reviews r
                  JOIN users u ON u.id = r.customer_id
                  JOIN bookings bk ON bk.id = r.booking_id
                 WHERE r.business_id = :businessId
                 ORDER BY r.created_at DESC
                 LIMIT :limit OFFSET :offset
                """)
            .param("businessId", businessId)
            .param("limit", safeSize)
            .param("offset", safePage * safeSize)
            .query(
                (rs, i) ->
                    new ReviewItem(
                        rs.getObject("id", UUID.class),
                        rs.getInt("rating"),
                        rs.getString("comment"),
                        User.publicName(rs.getString("full_name")),
                        rs.getString("staff_name"),
                        rs.getString("service_name"),
                        rs.getObject("created_at", OffsetDateTime.class).toInstant(),
                        true))
            .list();

    Map<Integer, Long> distribution = new LinkedHashMap<>();
    for (int star = 5; star >= 1; star--) {
      distribution.put(star, 0L);
    }
    jdbc.sql("SELECT rating, count(*) AS n FROM reviews WHERE business_id = :id GROUP BY rating")
        .param("id", businessId)
        .query(
            rs -> {
              distribution.put(rs.getInt("rating"), rs.getLong("n"));
            });
    long total = distribution.values().stream().mapToLong(Long::longValue).sum();
    long sum =
        distribution.entrySet().stream().mapToLong(e -> e.getKey() * e.getValue()).sum();
    Double average = total == 0 ? null : Math.round(sum * 10.0 / total) / 10.0;
    return new ReviewPage(items, safePage, safeSize, total, average, distribution);
  }

  /** Promedio y cantidad por barbero: {@code [promedio, cantidad]}. */
  @Transactional(readOnly = true)
  public Map<UUID, double[]> staffRatings(UUID businessId) {
    Map<UUID, double[]> result = new HashMap<>();
    jdbc.sql(
            """
            SELECT staff_id, avg(rating)::float8 AS average, count(*) AS n
              FROM reviews WHERE business_id = :id GROUP BY staff_id
            """)
        .param("id", businessId)
        .query(
            rs -> {
              result.put(
                  rs.getObject("staff_id", UUID.class),
                  new double[] {
                    Math.round(rs.getDouble("average") * 10.0) / 10.0, rs.getLong("n")
                  });
            });
    return result;
  }
}
