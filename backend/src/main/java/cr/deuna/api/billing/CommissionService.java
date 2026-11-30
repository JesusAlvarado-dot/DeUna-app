package cr.deuna.api.billing;

import cr.deuna.api.bookings.Booking;
import cr.deuna.api.bookings.BookingStatus;
import cr.deuna.api.config.TimeConfig;
import cr.deuna.api.shared.Money;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * Comisión por cita completada y subsidio de la promoción de lanzamiento.
 *
 * <p>Reglas (docs/negocio.md): la comisión se calcula al completar, con el porcentaje vigente,
 * y no se recalcula. Si el negocio está inscrito en una promoción activa que cubre el día de la
 * cita y no se pasó ningún límite (por negocio y mes, por mes, total y presupuesto), DEUNA cubre
 * la comisión. Las citas canceladas, rechazadas, vencidas o ausentes nunca se liquidan.
 *
 * <p>No mueve dinero: solo registra montos. Los cobros reales esperan un proveedor de pagos.
 */
@Service
public class CommissionService {

  private static final Logger log = LoggerFactory.getLogger(CommissionService.class);

  private final JdbcClient jdbc;
  private final PromotionRepository promotions;

  public CommissionService(JdbcClient jdbc, PromotionRepository promotions) {
    this.jdbc = jdbc;
    this.promotions = promotions;
  }

  public int commissionBasisPoints() {
    return jdbc.sql("SELECT commission_bp FROM platform_settings WHERE id = 1")
        .query(Integer.class)
        .single();
  }

  @Transactional(propagation = Propagation.MANDATORY)
  public void settle(Booking booking) {
    if (booking.getStatus() != BookingStatus.COMPLETED || booking.getCommissionCrc() != null) {
      return;
    }
    int bp = commissionBasisPoints();
    long commission = Money.percentOf(booking.getPriceCrc(), bp);
    LocalDate day = LocalDate.ofInstant(booking.getStartsAt(), TimeConfig.COSTA_RICA);

    UUID promotionId = null;
    boolean covered = false;
    for (UUID candidate : enrolledPromotions(booking.getBusinessId())) {
      Promotion promotion = promotions.lockById(candidate).orElse(null);
      if (promotion != null && promotion.covers(day) && hasRoom(promotion, booking, day, commission)) {
        promotionId = promotion.getId();
        covered = true;
        break;
      }
    }
    booking.settleCommission(bp, commission, promotionId, covered);
    log.info(
        "Cita {} liquidada: comisión ₡{} ({} pb){}",
        booking.getId(),
        commission,
        bp,
        covered ? " cubierta por la promoción" : "");
  }

  private List<UUID> enrolledPromotions(UUID businessId) {
    return jdbc.sql(
            "SELECT promotion_id FROM promotion_businesses WHERE business_id = :b ORDER BY joined_at")
        .param("b", businessId)
        .query(UUID.class)
        .list();
  }

  private boolean hasRoom(Promotion p, Booking booking, LocalDate day, long commission) {
    Instant monthStart = day.withDayOfMonth(1).atStartOfDay(TimeConfig.COSTA_RICA).toInstant();
    Instant nextMonth =
        day.withDayOfMonth(1).plusMonths(1).atStartOfDay(TimeConfig.COSTA_RICA).toInstant();

    var usage =
        jdbc.sql(
                """
                SELECT
                  count(*) FILTER (WHERE business_id = :b AND starts_at >= :from AND starts_at < :to)
                    AS business_month,
                  count(*) FILTER (WHERE starts_at >= :from AND starts_at < :to) AS month,
                  count(*) AS total,
                  coalesce(sum(subsidy_crc), 0) AS spent
                FROM bookings
                WHERE promotion_id = :p AND subsidized
                """)
            .param("b", booking.getBusinessId())
            .param("p", p.getId())
            .param("from", java.sql.Timestamp.from(monthStart))
            .param("to", java.sql.Timestamp.from(nextMonth))
            .query(
                (rs, i) ->
                    new long[] {
                      rs.getLong("business_month"),
                      rs.getLong("month"),
                      rs.getLong("total"),
                      rs.getLong("spent")
                    })
            .single();
    return usage[0] < p.getMaxPerBusinessMonth()
        && usage[1] < p.getMaxPerMonth()
        && usage[2] < p.getMaxTotal()
        && usage[3] + commission <= p.getSubsidyBudgetCrc();
  }

  /** Uso de una promoción para el panel de administración. */
  public record Usage(long thisMonth, long total, long spentCrc, long remainingCrc, long businesses) {}

  @Transactional(readOnly = true)
  public Usage usage(Promotion p, LocalDate today) {
    Instant monthStart = today.withDayOfMonth(1).atStartOfDay(TimeConfig.COSTA_RICA).toInstant();
    Instant nextMonth =
        today.withDayOfMonth(1).plusMonths(1).atStartOfDay(TimeConfig.COSTA_RICA).toInstant();
    long[] row =
        jdbc.sql(
                """
                SELECT count(*) FILTER (WHERE starts_at >= :from AND starts_at < :to) AS month,
                       count(*) AS total,
                       coalesce(sum(subsidy_crc), 0) AS spent
                FROM bookings WHERE promotion_id = :p AND subsidized
                """)
            .param("p", p.getId())
            .param("from", java.sql.Timestamp.from(monthStart))
            .param("to", java.sql.Timestamp.from(nextMonth))
            .query((rs, i) -> new long[] {rs.getLong("month"), rs.getLong("total"), rs.getLong("spent")})
            .single();
    long businesses =
        jdbc.sql("SELECT count(*) FROM promotion_businesses WHERE promotion_id = :p")
            .param("p", p.getId())
            .query(Long.class)
            .single();
    return new Usage(row[0], row[1], row[2], Math.max(0, p.getSubsidyBudgetCrc() - row[2]), businesses);
  }
}
