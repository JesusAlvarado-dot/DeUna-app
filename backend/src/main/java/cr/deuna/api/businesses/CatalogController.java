package cr.deuna.api.businesses;

import cr.deuna.api.config.DeunaProperties;
import cr.deuna.api.legal.LegalVersions;
import java.util.List;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Categorías de servicio e información general de la plataforma. */
@RestController
@RequestMapping("/api/v1")
public class CatalogController {

  private final JdbcClient jdbc;
  private final DeunaProperties properties;

  public CatalogController(JdbcClient jdbc, DeunaProperties properties) {
    this.jdbc = jdbc;
    this.properties = properties;
  }

  public record CategoryItem(String slug, String name, String icon, boolean active) {}

  public record AppInfo(
      boolean demoMode,
      int holdMinutes,
      String currency,
      String timezone,
      int maxDaysAhead,
      LegalInfo legal) {}

  /** Titular y versiones vigentes de los textos legales. Campos vacíos = pendientes. */
  public record LegalInfo(
      String holderName,
      String holderId,
      String address,
      String contactEmail,
      String termsVersion,
      String businessTermsVersion) {}

  @GetMapping("/categories")
  public List<CategoryItem> categories() {
    return jdbc.sql("SELECT slug, name, icon, active FROM categories ORDER BY position")
        .query(
            (rs, i) ->
                new CategoryItem(
                    rs.getString("slug"),
                    rs.getString("name"),
                    rs.getString("icon"),
                    rs.getBoolean("active")))
        .list();
  }

  /** La app lo usa para mostrar el aviso de "datos de demostración" y el tiempo de retención. */
  @GetMapping("/app-info")
  public AppInfo appInfo() {
    return new AppInfo(
        properties.demo().enabled(),
        properties.booking().holdMinutes(),
        properties.currency(),
        properties.timezone(),
        properties.booking().maxDaysAhead(),
        legalInfo());
  }

  private LegalInfo legalInfo() {
    DeunaProperties.Legal legal = properties.legal();
    return new LegalInfo(
        trim(legal.holderName()),
        trim(legal.holderId()),
        trim(legal.address()),
        trim(legal.contactEmail()),
        LegalVersions.TERMS,
        LegalVersions.BUSINESS_TERMS);
  }

  private static String trim(String s) {
    return s == null ? "" : s.trim();
  }
}
