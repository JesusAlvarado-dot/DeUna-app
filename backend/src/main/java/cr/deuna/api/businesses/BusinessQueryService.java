package cr.deuna.api.businesses;

import cr.deuna.api.config.TimeConfig;
import cr.deuna.api.reviews.ReviewQueryService;
import cr.deuna.api.reviews.ReviewQueryService.ReviewItem;
import cr.deuna.api.shared.ApiException;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Clock;
import java.time.ZonedDateTime;
import java.util.Collection;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Consultas públicas de establecimientos: búsqueda por cercanía y filtros, y ficha completa.
 *
 * <p>La distancia se calcula en SQL con la fórmula de Haversine sobre latitud/longitud. Cuando
 * PostGIS esté instalado se reemplaza por {@code ST_DWithin} sobre {@code geography} (ADR-002).
 */
@Service
public class BusinessQueryService {

  public static final int DEFAULT_RADIUS_KM = 25;
  public static final int MAX_RADIUS_KM = 300;
  private static final double EARTH_RADIUS_KM = 6371.0088;

  private final JdbcClient jdbc;
  private final BusinessRepository businesses;
  private final BusinessHoursRepository hours;
  private final BusinessPhotoRepository photos;
  private final ServiceOfferingRepository services;
  private final StaffRepository staff;
  private final ReviewQueryService reviews;
  private final Clock clock;

  public BusinessQueryService(
      JdbcClient jdbc,
      BusinessRepository businesses,
      BusinessHoursRepository hours,
      BusinessPhotoRepository photos,
      ServiceOfferingRepository services,
      StaffRepository staff,
      ReviewQueryService reviews,
      Clock clock) {
    this.jdbc = jdbc;
    this.businesses = businesses;
    this.hours = hours;
    this.photos = photos;
    this.services = services;
    this.staff = staff;
    this.reviews = reviews;
    this.clock = clock;
  }

  public enum Sort {
    DISTANCE,
    RATING,
    PRICE
  }

  public record SearchCriteria(
      Double latitude,
      Double longitude,
      Integer radiusKm,
      String query,
      String category,
      Sort sort,
      Long maxPriceCrc,
      Double minRating,
      Collection<UUID> onlyIds) {}

  public record BusinessSummary(
      UUID id,
      String name,
      String categorySlug,
      String address,
      String district,
      String canton,
      double latitude,
      double longitude,
      Double distanceKm,
      Double ratingAverage,
      int ratingCount,
      Long minPriceCrc,
      int accentHue,
      boolean openNow,
      Integer todayOpenMinute,
      Integer todayCloseMinute) {}

  public record PhotoItem(UUID id, String url, String caption) {}

  public record HoursItem(int dayOfWeek, int openMinute, int closeMinute) {}

  public record ServiceItem(
      UUID id, String name, String description, int durationMinutes, long priceCrc, String kind) {}

  public record StaffItem(
      UUID id,
      String displayName,
      String specialty,
      String bio,
      Double ratingAverage,
      int ratingCount) {}

  public record BusinessDetail(
      UUID id,
      String name,
      String categorySlug,
      String description,
      String phone,
      String address,
      String district,
      String canton,
      String province,
      double latitude,
      double longitude,
      Double ratingAverage,
      int ratingCount,
      int accentHue,
      boolean openNow,
      List<PhotoItem> photos,
      List<HoursItem> hours,
      List<ServiceItem> services,
      List<StaffItem> staff,
      List<ReviewItem> recentReviews) {}

  @Transactional(readOnly = true)
  public List<BusinessSummary> search(SearchCriteria criteria) {
    boolean hasPoint = criteria.latitude() != null && criteria.longitude() != null;
    Map<String, Object> params = new HashMap<>();
    ZonedDateTime now = ZonedDateTime.now(clock.withZone(TimeConfig.COSTA_RICA));
    params.put("dow", now.getDayOfWeek().getValue());

    String distanceExpr = "NULL::double precision";
    if (hasPoint) {
      params.put("lat", criteria.latitude());
      params.put("lng", criteria.longitude());
      distanceExpr =
          EARTH_RADIUS_KM
              + " * 2 * asin(least(1.0, sqrt("
              + "power(sin(radians(b.latitude - :lat) / 2), 2)"
              + " + cos(radians(:lat)) * cos(radians(b.latitude))"
              + " * power(sin(radians(b.longitude - :lng) / 2), 2))))";
    }

    var sql = new StringBuilder();
    sql.append(
        """
        WITH base AS (
          SELECT b.id, b.name, b.category_slug, b.address, b.district, b.canton,
                 b.latitude, b.longitude, b.rating_sum, b.rating_count, b.accent_hue,
                 (SELECT min(s.price_crc) FROM services s
                   WHERE s.business_id = b.id AND s.active AND s.deleted_at IS NULL) AS min_price,
                 h.open_minute, h.close_minute,
        """);
    sql.append("       ").append(distanceExpr).append(" AS distance_km\n");
    sql.append(
        """
          FROM businesses b
          LEFT JOIN business_hours h ON h.business_id = b.id AND h.day_of_week = :dow
          WHERE b.deleted_at IS NULL AND b.status = 'ACTIVE'
        """);
    if (criteria.category() != null && !criteria.category().isBlank()) {
      sql.append("    AND b.category_slug = :category\n");
      params.put("category", criteria.category());
    }
    if (criteria.query() != null && !criteria.query().isBlank()) {
      sql.append(
          """
              AND (b.name ILIKE :q OR b.district ILIKE :q OR b.canton ILIKE :q
                   OR EXISTS (SELECT 1 FROM services s WHERE s.business_id = b.id
                              AND s.active AND s.deleted_at IS NULL AND s.name ILIKE :q))
          """);
      params.put("q", "%" + escapeLike(criteria.query().trim()) + "%");
    }
    if (criteria.onlyIds() != null) {
      if (criteria.onlyIds().isEmpty()) {
        return List.of();
      }
      sql.append("    AND b.id IN (:ids)\n");
      params.put("ids", criteria.onlyIds());
    }
    sql.append(")\nSELECT * FROM base WHERE true\n");
    if (hasPoint && criteria.onlyIds() == null) {
      int radius =
          Math.clamp(
              criteria.radiusKm() == null ? DEFAULT_RADIUS_KM : criteria.radiusKm(),
              1,
              MAX_RADIUS_KM);
      sql.append("  AND distance_km <= :radius\n");
      params.put("radius", (double) radius);
    }
    if (criteria.maxPriceCrc() != null) {
      sql.append("  AND min_price <= :maxPrice\n");
      params.put("maxPrice", criteria.maxPriceCrc());
    }
    if (criteria.minRating() != null) {
      sql.append("  AND rating_count > 0 AND rating_sum::float8 / rating_count >= :minRating\n");
      params.put("minRating", criteria.minRating());
    }
    Sort sort = criteria.sort() == null ? (hasPoint ? Sort.DISTANCE : Sort.RATING) : criteria.sort();
    if (sort == Sort.DISTANCE && !hasPoint) {
      sort = Sort.RATING;
    }
    sql.append(
        switch (sort) {
          case DISTANCE -> "ORDER BY distance_km ASC, name ASC\n";
          case RATING ->
              "ORDER BY CASE WHEN rating_count = 0 THEN 0 ELSE rating_sum::float8 / rating_count END"
                  + " DESC, rating_count DESC, name ASC\n";
          case PRICE -> "ORDER BY min_price ASC NULLS LAST, name ASC\n";
        });
    sql.append("LIMIT 100");

    int minuteOfDay = now.getHour() * 60 + now.getMinute();
    return jdbc.sql(sql.toString())
        .params(params)
        .query((rs, i) -> toSummary(rs, minuteOfDay))
        .list();
  }

  @Transactional(readOnly = true)
  public BusinessDetail detail(UUID businessId) {
    Business business =
        businesses
            .findById(businessId)
            .filter(Business::isVisible)
            .orElseThrow(() -> ApiException.notFound("El establecimiento"));

    List<HoursItem> hourItems =
        hours.findByBusinessIdOrderByDayOfWeekAsc(businessId).stream()
            .map(h -> new HoursItem(h.getDayOfWeek(), h.getOpenMinute(), h.getCloseMinute()))
            .toList();

    Map<UUID, double[]> staffRatings = reviews.staffRatings(businessId);
    List<StaffItem> staffItems =
        staff.findByBusinessIdAndDeletedAtIsNullOrderByPositionAscDisplayNameAsc(businessId).stream()
            .filter(StaffMember::isBookable)
            .map(
                s -> {
                  double[] rating = staffRatings.get(s.getId());
                  return new StaffItem(
                      s.getId(),
                      s.getDisplayName(),
                      s.getSpecialty(),
                      s.getBio(),
                      rating == null ? null : rating[0],
                      rating == null ? 0 : (int) rating[1]);
                })
            .toList();

    List<ServiceItem> serviceItems =
        services.findByBusinessIdAndDeletedAtIsNullOrderByPositionAscNameAsc(businessId).stream()
            .filter(ServiceOffering::isBookable)
            .map(
                s ->
                    new ServiceItem(
                        s.getId(),
                        s.getName(),
                        s.getDescription(),
                        s.getDurationMinutes(),
                        s.getPriceCrc(),
                        s.getKind().name()))
            .toList();

    List<PhotoItem> photoItems =
        photos.findByBusinessIdOrderByPositionAsc(businessId).stream()
            .map(p -> new PhotoItem(p.getId(), p.getUrl(), p.getCaption()))
            .toList();

    ZonedDateTime now = ZonedDateTime.now(clock.withZone(TimeConfig.COSTA_RICA));
    int minuteOfDay = now.getHour() * 60 + now.getMinute();
    boolean openNow =
        hourItems.stream()
            .anyMatch(
                h ->
                    h.dayOfWeek() == now.getDayOfWeek().getValue()
                        && minuteOfDay >= h.openMinute()
                        && minuteOfDay < h.closeMinute());

    return new BusinessDetail(
        business.getId(),
        business.getName(),
        business.getCategorySlug(),
        business.getDescription(),
        business.getPhone(),
        business.getAddress(),
        business.getDistrict(),
        business.getCanton(),
        business.getProvince(),
        business.getLatitude(),
        business.getLongitude(),
        business.ratingAverage(),
        business.getRatingCount(),
        business.getAccentHue(),
        openNow,
        photoItems,
        hourItems,
        serviceItems,
        staffItems,
        reviews.page(businessId, 0, 3).items());
  }

  private static BusinessSummary toSummary(ResultSet rs, int minuteOfDay) throws SQLException {
    int ratingSum = rs.getInt("rating_sum");
    int ratingCount = rs.getInt("rating_count");
    Integer open = (Integer) rs.getObject("open_minute");
    Integer close = (Integer) rs.getObject("close_minute");
    Double distance = (Double) rs.getObject("distance_km");
    Long minPrice = (Long) rs.getObject("min_price");
    return new BusinessSummary(
        rs.getObject("id", UUID.class),
        rs.getString("name"),
        rs.getString("category_slug"),
        rs.getString("address"),
        rs.getString("district"),
        rs.getString("canton"),
        rs.getDouble("latitude"),
        rs.getDouble("longitude"),
        distance == null ? null : Math.round(distance * 10.0) / 10.0,
        ratingCount == 0 ? null : Math.round(ratingSum * 10.0 / ratingCount) / 10.0,
        ratingCount,
        minPrice,
        rs.getInt("accent_hue"),
        open != null && minuteOfDay >= open && minuteOfDay < close,
        open,
        close);
  }

  static String escapeLike(String input) {
    var out = new StringBuilder(input.length());
    for (char c : input.toCharArray()) {
      if (c == '\\' || c == '%' || c == '_') {
        out.append('\\');
      }
      out.append(c);
    }
    return out.toString();
  }
}
