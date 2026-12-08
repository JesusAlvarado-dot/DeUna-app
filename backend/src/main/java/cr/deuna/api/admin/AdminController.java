package cr.deuna.api.admin;

import cr.deuna.api.admin.AdminService.BookingRow;
import cr.deuna.api.admin.AdminService.BusinessRow;
import cr.deuna.api.admin.AdminService.Overview;
import cr.deuna.api.admin.AdminService.UserRow;
import cr.deuna.api.billing.Promotion;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Panel de administración de DEUNA. Toda la ruta exige rol ADMIN (SecurityConfig). */
@RestController
@RequestMapping("/api/v1/admin")
@SecurityRequirement(name = "bearer")
public class AdminController {

  private final AdminService admin;

  public AdminController(AdminService admin) {
    this.admin = admin;
  }

  @GetMapping("/overview")
  public Overview overview() {
    return admin.overview();
  }

  // ---------- Negocios ----------

  public record NewBusinessBody(
      /** Categoría activa (barberia, unas…). Vacía = barbería, por compatibilidad. */
      @Size(max = 40) String categorySlug,
      @NotBlank @Size(max = 120) String name,
      @NotBlank @Size(max = 120) String ownerName,
      @NotBlank @Email String ownerEmail,
      @Size(max = 30) String phone,
      @NotBlank @Size(max = 250) String address,
      @Size(max = 80) String district,
      @Size(max = 80) String canton,
      @Size(max = 80) String province,
      @NotNull @DecimalMin("-90") @DecimalMax("90") Double latitude,
      @NotNull @DecimalMin("-180") @DecimalMax("180") Double longitude) {}

  @GetMapping("/businesses")
  public List<BusinessRow> businesses(@RequestParam(required = false) String status) {
    return admin.businesses(status);
  }

  @PostMapping("/businesses")
  @ResponseStatus(HttpStatus.CREATED)
  public Map<String, UUID> createBusiness(@Valid @RequestBody NewBusinessBody body) {
    var business =
        admin.createBusiness(
            new AdminService.NewBusiness(
                body.categorySlug() == null || body.categorySlug().isBlank()
                    ? "barberia"
                    : body.categorySlug(),
                body.name(),
                body.ownerName(),
                body.ownerEmail(),
                body.phone(),
                body.address(),
                body.district(),
                body.canton(),
                body.province(),
                body.latitude(),
                body.longitude()));
    return Map.of("id", business.getId());
  }

  @PostMapping("/businesses/{id}/approve")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void approve(@PathVariable UUID id) {
    admin.setBusinessStatus(id, true);
  }

  @PostMapping("/businesses/{id}/suspend")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void suspend(@PathVariable UUID id) {
    admin.setBusinessStatus(id, false);
  }

  // ---------- Usuarios y reservas ----------

  @GetMapping("/users")
  public List<UserRow> users(@RequestParam(required = false) String q) {
    return admin.users(q);
  }

  @GetMapping("/bookings")
  public List<BookingRow> bookings(@RequestParam(required = false) String status) {
    return admin.bookings(status);
  }

  // ---------- Configuración ----------

  public record CategoryBody(@NotNull Boolean active) {}

  @PutMapping("/categories/{slug}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void category(@PathVariable String slug, @Valid @RequestBody CategoryBody body) {
    admin.setCategoryActive(slug, body.active());
  }

  public record SettingsBody(@NotNull @Min(0) @Max(3000) Integer commissionBasisPoints) {}

  @GetMapping("/settings")
  public SettingsBody settings() {
    return new SettingsBody(admin.commissionBasisPoints());
  }

  @PutMapping("/settings")
  public SettingsBody updateSettings(@Valid @RequestBody SettingsBody body) {
    admin.setCommissionBasisPoints(body.commissionBasisPoints());
    return settings();
  }

  // ---------- Promociones ----------

  public record PromotionDto(
      UUID id,
      String name,
      boolean active,
      LocalDate startsOn,
      LocalDate endsOn,
      int maxBusinesses,
      int maxPerBusinessMonth,
      int maxPerMonth,
      int maxTotal,
      long subsidyBudgetCrc,
      long launchBudgetCrc,
      long subsidizedThisMonth,
      long subsidizedTotal,
      long subsidySpentCrc,
      long subsidyRemainingCrc,
      List<AdminService.BusinessRef> businesses) {}

  public record PromotionBody(
      @NotBlank @Size(max = 120) String name,
      @NotNull Boolean active,
      @NotNull LocalDate startsOn,
      @NotNull LocalDate endsOn,
      @NotNull @Min(0) Integer maxBusinesses,
      @NotNull @Min(0) Integer maxPerBusinessMonth,
      @NotNull @Min(0) Integer maxPerMonth,
      @NotNull @Min(0) Integer maxTotal,
      @NotNull @Min(0) Long subsidyBudgetCrc,
      @NotNull @Min(0) Long launchBudgetCrc) {}

  @GetMapping("/promotions")
  public List<PromotionDto> promotions() {
    return admin.promotions().stream()
        .map(
            v -> {
              Promotion p = v.promotion();
              return new PromotionDto(
                  p.getId(),
                  p.getName(),
                  p.isActive(),
                  p.getStartsOn(),
                  p.getEndsOn(),
                  p.getMaxBusinesses(),
                  p.getMaxPerBusinessMonth(),
                  p.getMaxPerMonth(),
                  p.getMaxTotal(),
                  p.getSubsidyBudgetCrc(),
                  p.getLaunchBudgetCrc(),
                  v.usage().thisMonth(),
                  v.usage().total(),
                  v.usage().spentCrc(),
                  v.usage().remainingCrc(),
                  v.businesses());
            })
        .toList();
  }

  @PutMapping("/promotions/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void updatePromotion(@PathVariable UUID id, @Valid @RequestBody PromotionBody body) {
    admin.updatePromotion(
        id,
        new Promotion.Terms(
            body.name(),
            body.active(),
            body.startsOn(),
            body.endsOn(),
            body.maxBusinesses(),
            body.maxPerBusinessMonth(),
            body.maxPerMonth(),
            body.maxTotal(),
            body.subsidyBudgetCrc(),
            body.launchBudgetCrc()));
  }

  @PostMapping("/promotions/{id}/businesses/{businessId}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void enroll(@PathVariable UUID id, @PathVariable UUID businessId) {
    admin.enroll(id, businessId, true);
  }

  @DeleteMapping("/promotions/{id}/businesses/{businessId}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void unenroll(@PathVariable UUID id, @PathVariable UUID businessId) {
    admin.enroll(id, businessId, false);
  }
}
