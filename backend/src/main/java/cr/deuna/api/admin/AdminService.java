package cr.deuna.api.admin;

import cr.deuna.api.auth.AccountService;
import cr.deuna.api.billing.CommissionService;
import cr.deuna.api.billing.Promotion;
import cr.deuna.api.billing.PromotionRepository;
import cr.deuna.api.businesses.Business;
import cr.deuna.api.businesses.BusinessRepository;
import cr.deuna.api.config.TimeConfig;
import cr.deuna.api.shared.ApiException;
import cr.deuna.api.users.Role;
import cr.deuna.api.users.User;
import java.sql.Timestamp;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Operaciones del panel de administración de DEUNA (rol ADMIN). */
@Service
public class AdminService {

  private static final Logger log = LoggerFactory.getLogger(AdminService.class);

  private final JdbcClient jdbc;
  private final BusinessRepository businesses;
  private final PromotionRepository promotions;
  private final CommissionService commissions;
  private final AccountService accounts;
  private final Clock clock;

  public AdminService(
      JdbcClient jdbc,
      BusinessRepository businesses,
      PromotionRepository promotions,
      CommissionService commissions,
      AccountService accounts,
      Clock clock) {
    this.jdbc = jdbc;
    this.businesses = businesses;
    this.promotions = promotions;
    this.commissions = commissions;
    this.accounts = accounts;
    this.clock = clock;
  }

  private LocalDate today() {
    return LocalDate.now(clock.withZone(TimeConfig.COSTA_RICA));
  }

  private Timestamp monthStart() {
    return Timestamp.from(today().withDayOfMonth(1).atStartOfDay(TimeConfig.COSTA_RICA).toInstant());
  }

  private Timestamp nextMonthStart() {
    return Timestamp.from(
        today().withDayOfMonth(1).plusMonths(1).atStartOfDay(TimeConfig.COSTA_RICA).toInstant());
  }

  // ---------- Resumen ----------

  public record Overview(
      Map<String, Long> usersByRole,
      Map<String, Long> businessesByStatus,
      Map<String, Long> monthBookingsByStatus,
      long monthRevenueCrc,
      long monthCommissionCrc,
      long monthSubsidyCrc,
      long monthSubsidized,
      long newCustomersThisMonth) {}

  @Transactional(readOnly = true)
  public Overview overview() {
    Map<String, Long> users = countBy("SELECT role AS k, count(*) AS n FROM users WHERE deleted_at IS NULL GROUP BY role");
    Map<String, Long> shops =
        countBy("SELECT status AS k, count(*) AS n FROM businesses WHERE deleted_at IS NULL GROUP BY status");
    Map<String, Long> bookingsByStatus =
        jdbc.sql(
                "SELECT status AS k, count(*) AS n FROM bookings WHERE starts_at >= :from AND starts_at < :to"
                    + " AND status <> 'EXPIRED' GROUP BY status")
            .param("from", monthStart())
            .param("to", nextMonthStart())
            .query((rs, i) -> Map.entry(rs.getString("k"), rs.getLong("n")))
            .list()
            .stream()
            .collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue));
    long[] money =
        jdbc.sql(
                """
                SELECT coalesce(sum(price_crc), 0) AS revenue,
                       coalesce(sum(coalesce(commission_crc, 0) - subsidy_crc), 0) AS commission,
                       coalesce(sum(subsidy_crc), 0) AS subsidy,
                       count(*) FILTER (WHERE subsidized) AS subsidized
                FROM bookings WHERE status = 'COMPLETED' AND starts_at >= :from AND starts_at < :to
                """)
            .param("from", monthStart())
            .param("to", nextMonthStart())
            .query(
                (rs, i) ->
                    new long[] {
                      rs.getLong("revenue"),
                      rs.getLong("commission"),
                      rs.getLong("subsidy"),
                      rs.getLong("subsidized")
                    })
            .single();
    long newCustomers =
        jdbc.sql(
                "SELECT count(*) FROM users WHERE role = 'CUSTOMER' AND deleted_at IS NULL"
                    + " AND created_at >= :from")
            .param("from", monthStart())
            .query(Long.class)
            .single();
    return new Overview(users, shops, bookingsByStatus, money[0], money[1], money[2], money[3], newCustomers);
  }

  private Map<String, Long> countBy(String sql) {
    return jdbc.sql(sql)
        .query((rs, i) -> Map.entry(rs.getString("k"), rs.getLong("n")))
        .list()
        .stream()
        .collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue));
  }

  // ---------- Negocios ----------

  public record BusinessRow(
      UUID id,
      String name,
      String categorySlug,
      String status,
      String area,
      String ownerName,
      String ownerEmail,
      Double ratingAverage,
      int ratingCount,
      long monthCompleted,
      boolean inPromotion,
      Instant createdAt) {}

  @Transactional(readOnly = true)
  public List<BusinessRow> businesses(String status) {
    String filter = status == null || status.isBlank() ? "" : " AND b.status = :status";
    var query =
        jdbc.sql(
                """
                SELECT b.id, b.name, b.category_slug, b.status, concat_ws(', ', b.district, b.canton) AS area,
                       u.full_name, u.email, b.rating_sum, b.rating_count, b.created_at,
                       (SELECT count(*) FROM bookings bk WHERE bk.business_id = b.id
                          AND bk.status = 'COMPLETED' AND bk.starts_at >= :from AND bk.starts_at < :to)
                         AS month_completed,
                       EXISTS (SELECT 1 FROM promotion_businesses pb WHERE pb.business_id = b.id)
                         AS in_promotion
                FROM businesses b JOIN users u ON u.id = b.owner_id
                WHERE b.deleted_at IS NULL"""
                    + filter
                    + " ORDER BY b.status, b.name")
            .param("from", monthStart())
            .param("to", nextMonthStart());
    if (!filter.isEmpty()) {
      query = query.param("status", status.toUpperCase());
    }
    return query
        .query(
            (rs, i) -> {
              int count = rs.getInt("rating_count");
              return new BusinessRow(
                  rs.getObject("id", UUID.class),
                  rs.getString("name"),
                  rs.getString("category_slug"),
                  rs.getString("status"),
                  rs.getString("area"),
                  rs.getString("full_name"),
                  rs.getString("email"),
                  count == 0 ? null : Math.round(rs.getInt("rating_sum") * 10.0 / count) / 10.0,
                  count,
                  rs.getLong("month_completed"),
                  rs.getBoolean("in_promotion"),
                  rs.getObject("created_at", OffsetDateTime.class).toInstant());
            })
        .list();
  }

  public record NewBusiness(
      String categorySlug,
      String name,
      String ownerName,
      String ownerEmail,
      String phone,
      String address,
      String district,
      String canton,
      String province,
      double latitude,
      double longitude) {}

  /**
   * Da de alta un negocio (barbería, salón de uñas…): crea (o reutiliza) la cuenta del dueño, le
   * envía el enlace para definir su contraseña y deja el negocio PENDIENTE hasta que DEUNA lo
   * apruebe.
   */
  @Transactional
  public Business createBusiness(NewBusiness input) {
    Boolean activeCategory =
        jdbc.sql("SELECT active FROM categories WHERE slug = :slug")
            .param("slug", input.categorySlug())
            .query(Boolean.class)
            .optional()
            .orElse(null);
    if (activeCategory == null || !activeCategory) {
      throw ApiException.badRequest(
          "CATEGORY_NOT_AVAILABLE", "Esa categoría todavía no está disponible en DEUNA.");
    }
    User owner =
        accounts.invite(
            input.ownerEmail(),
            input.ownerName(),
            Role.BUSINESS_OWNER,
            "Registramos " + input.name() + " en DEUNA. Entrá al panel para cargar servicios,"
                + " equipo, horario y fotos; cuando esté listo lo publicamos.");
    if (accounts.hasBusiness(owner.getId())) {
      throw ApiException.conflict(
          "OWNER_HAS_BUSINESS", "Ese dueño ya tiene un negocio registrado en DEUNA.");
    }
    var business =
        new Business(
            owner.getId(),
            input.categorySlug(),
            input.name(),
            input.address(),
            input.latitude(),
            input.longitude(),
            (int) (Math.abs(input.name().hashCode()) % 360),
            clock.instant());
    business.updateInfo(
        input.name(),
        null,
        input.phone(),
        input.address(),
        input.district(),
        input.canton(),
        input.province(),
        input.latitude(),
        input.longitude());
    business.markPending();
    Business saved = businesses.save(business);
    log.info("Negocio {} creado por administración (pendiente de aprobación)", saved.getId());
    return saved;
  }

  @Transactional
  public void setBusinessStatus(UUID businessId, boolean approve) {
    Business business =
        businesses.findById(businessId).orElseThrow(() -> ApiException.notFound("El negocio"));
    if (approve) {
      business.approve();
    } else {
      business.suspend();
    }
    log.info("Negocio {} → {}", businessId, business.getStatus());
  }

  // ---------- Usuarios y reservas ----------

  public record UserRow(
      UUID id, String fullName, String email, String role, boolean emailVerified, Instant createdAt) {}

  @Transactional(readOnly = true)
  public List<UserRow> users(String search) {
    String q = search == null ? "" : search.trim().toLowerCase();
    return jdbc.sql(
            """
            SELECT id, full_name, email, role, email_verified_at IS NOT NULL AS verified, created_at
            FROM users
            WHERE deleted_at IS NULL
              AND (:q = '' OR lower(full_name) LIKE :like OR email LIKE :like)
            ORDER BY created_at DESC LIMIT 100
            """)
        .param("q", q)
        .param("like", "%" + q.replace("%", "").replace("_", "") + "%")
        .query(
            (rs, i) ->
                new UserRow(
                    rs.getObject("id", UUID.class),
                    rs.getString("full_name"),
                    rs.getString("email"),
                    rs.getString("role"),
                    rs.getBoolean("verified"),
                    rs.getObject("created_at", OffsetDateTime.class).toInstant()))
        .list();
  }

  public record BookingRow(
      UUID id,
      String status,
      String businessName,
      String customerName,
      String serviceName,
      long priceCrc,
      Long commissionCrc,
      boolean subsidized,
      Instant startsAt) {}

  @Transactional(readOnly = true)
  public List<BookingRow> bookings(String status) {
    String filter = status == null || status.isBlank() ? "" : " AND bk.status = :status";
    var query =
        jdbc.sql(
            """
            SELECT bk.id, bk.status, b.name AS business, u.full_name AS customer, bk.service_name,
                   bk.price_crc, bk.commission_crc, bk.subsidized, bk.starts_at
            FROM bookings bk
            JOIN businesses b ON b.id = bk.business_id
            JOIN users u ON u.id = bk.customer_id
            WHERE bk.status NOT IN ('HELD', 'EXPIRED')"""
                + filter
                + " ORDER BY bk.starts_at DESC LIMIT 200");
    if (!filter.isEmpty()) {
      query = query.param("status", status.toUpperCase());
    }
    return query
        .query(
            (rs, i) ->
                new BookingRow(
                    rs.getObject("id", UUID.class),
                    rs.getString("status"),
                    rs.getString("business"),
                    rs.getString("customer"),
                    rs.getString("service_name"),
                    rs.getLong("price_crc"),
                    (Long) rs.getObject("commission_crc"),
                    rs.getBoolean("subsidized"),
                    rs.getObject("starts_at", OffsetDateTime.class).toInstant()))
        .list();
  }

  // ---------- Configuración ----------

  @Transactional
  public void setCategoryActive(String slug, boolean active) {
    int updated =
        jdbc.sql("UPDATE categories SET active = :a WHERE slug = :s")
            .param("a", active)
            .param("s", slug)
            .update();
    if (updated == 0) {
      throw ApiException.notFound("La categoría");
    }
  }

  public int commissionBasisPoints() {
    return commissions.commissionBasisPoints();
  }

  /** Cambia el porcentaje para citas que se completen de ahora en adelante (no recalcula). */
  @Transactional
  public void setCommissionBasisPoints(int basisPoints) {
    if (basisPoints < 0 || basisPoints > 3000) {
      throw ApiException.badRequest("BAD_COMMISSION", "La comisión debe estar entre 0 % y 30 %.");
    }
    jdbc.sql("UPDATE platform_settings SET commission_bp = :bp, updated_at = now() WHERE id = 1")
        .param("bp", basisPoints)
        .update();
    log.info("Comisión de la plataforma cambiada a {} pb", basisPoints);
  }

  // ---------- Promociones ----------

  public record PromotionView(Promotion promotion, CommissionService.Usage usage, List<BusinessRef> businesses) {}

  public record BusinessRef(UUID id, String name) {}

  @Transactional(readOnly = true)
  public List<PromotionView> promotions() {
    return promotions.findAllByOrderByStartsOnDesc().stream()
        .map(
            p ->
                new PromotionView(
                    p,
                    commissions.usage(p, today()),
                    jdbc.sql(
                            """
                            SELECT b.id, b.name FROM promotion_businesses pb
                            JOIN businesses b ON b.id = pb.business_id
                            WHERE pb.promotion_id = :p ORDER BY pb.joined_at
                            """)
                        .param("p", p.getId())
                        .query((rs, i) -> new BusinessRef(rs.getObject("id", UUID.class), rs.getString("name")))
                        .list()))
        .toList();
  }

  @Transactional
  public void updatePromotion(UUID id, Promotion.Terms terms) {
    Promotion p = promotions.findById(id).orElseThrow(() -> ApiException.notFound("La promoción"));
    try {
      p.update(terms, clock.instant());
    } catch (IllegalArgumentException e) {
      throw ApiException.badRequest("BAD_DATES", e.getMessage() + ".");
    }
  }

  @Transactional
  public void enroll(UUID promotionId, UUID businessId, boolean enroll) {
    Promotion p =
        promotions.lockById(promotionId).orElseThrow(() -> ApiException.notFound("La promoción"));
    businesses.findById(businessId).orElseThrow(() -> ApiException.notFound("El negocio"));
    if (!enroll) {
      jdbc.sql("DELETE FROM promotion_businesses WHERE promotion_id = :p AND business_id = :b")
          .param("p", promotionId)
          .param("b", businessId)
          .update();
      return;
    }
    long enrolled =
        jdbc.sql("SELECT count(*) FROM promotion_businesses WHERE promotion_id = :p")
            .param("p", promotionId)
            .query(Long.class)
            .single();
    if (enrolled >= p.getMaxBusinesses()) {
      throw ApiException.conflict(
          "PROMOTION_FULL", "La promoción ya tiene sus " + p.getMaxBusinesses() + " negocios.");
    }
    jdbc.sql(
            """
            INSERT INTO promotion_businesses (promotion_id, business_id, joined_at)
            VALUES (:p, :b, now()) ON CONFLICT DO NOTHING
            """)
        .param("p", promotionId)
        .param("b", businessId)
        .update();
  }
}
