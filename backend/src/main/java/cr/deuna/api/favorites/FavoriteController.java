package cr.deuna.api.favorites;

import cr.deuna.api.businesses.BusinessQueryService;
import cr.deuna.api.businesses.BusinessQueryService.BusinessSummary;
import cr.deuna.api.businesses.BusinessQueryService.SearchCriteria;
import cr.deuna.api.businesses.BusinessRepository;
import cr.deuna.api.businesses.Business;
import cr.deuna.api.shared.ApiException;
import cr.deuna.api.shared.CurrentUser;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import java.time.Clock;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/me/favorites")
@SecurityRequirement(name = "bearer")
public class FavoriteController {

  private final JdbcClient jdbc;
  private final BusinessRepository businesses;
  private final BusinessQueryService queries;
  private final Clock clock;

  public FavoriteController(
      JdbcClient jdbc, BusinessRepository businesses, BusinessQueryService queries, Clock clock) {
    this.jdbc = jdbc;
    this.businesses = businesses;
    this.queries = queries;
    this.clock = clock;
  }

  @GetMapping
  @Transactional(readOnly = true)
  public List<BusinessSummary> list(
      @AuthenticationPrincipal Jwt jwt,
      @RequestParam(required = false) Double lat,
      @RequestParam(required = false) Double lng) {
    List<UUID> ids = ids(jwt);
    return queries.search(
        new SearchCriteria(
            lat == null || lng == null ? null : lat,
            lat == null || lng == null ? null : lng,
            null,
            null,
            null,
            null,
            null,
            null,
            ids));
  }

  @GetMapping("/ids")
  public List<UUID> ids(@AuthenticationPrincipal Jwt jwt) {
    return jdbc.sql(
            "SELECT business_id FROM favorites WHERE user_id = :user ORDER BY created_at DESC")
        .param("user", CurrentUser.id(jwt))
        .query(UUID.class)
        .list();
  }

  @PutMapping("/{businessId}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void add(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID businessId) {
    businesses
        .findById(businessId)
        .filter(Business::isVisible)
        .orElseThrow(() -> ApiException.notFound("El establecimiento"));
    jdbc.sql(
            """
            INSERT INTO favorites (user_id, business_id, created_at)
            VALUES (:user, :business, :now) ON CONFLICT DO NOTHING
            """)
        .param("user", CurrentUser.id(jwt))
        .param("business", businessId)
        .param("now", OffsetDateTime.now(clock))
        .update();
  }

  @DeleteMapping("/{businessId}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void remove(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID businessId) {
    jdbc.sql("DELETE FROM favorites WHERE user_id = :user AND business_id = :business")
        .param("user", CurrentUser.id(jwt))
        .param("business", businessId)
        .update();
  }
}
