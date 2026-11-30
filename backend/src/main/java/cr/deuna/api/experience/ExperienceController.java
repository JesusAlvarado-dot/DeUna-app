package cr.deuna.api.experience;

import cr.deuna.api.businesses.ServiceKind;
import cr.deuna.api.shared.ApiException;
import cr.deuna.api.shared.CurrentUser;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import java.time.LocalDate;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
public class ExperienceController {

  private final QuickBookingService quick;
  private final WaitlistService waitlist;

  public ExperienceController(QuickBookingService quick, WaitlistService waitlist) {
    this.quick = quick;
    this.waitlist = waitlist;
  }

  /** "De una": primeros espacios libres cerca, para un tipo de servicio. Público. */
  @GetMapping("/businesses/quick-slots")
  public List<QuickBookingService.QuickSlot> quickSlots(
      @RequestParam double lat,
      @RequestParam double lng,
      @RequestParam(defaultValue = "CORTE") String kind,
      @RequestParam(defaultValue = "10") int radiusKm) {
    ServiceKind parsed;
    try {
      parsed = ServiceKind.valueOf(kind.toUpperCase(Locale.ROOT));
    } catch (IllegalArgumentException e) {
      throw ApiException.badRequest("BAD_KIND", "Tipo de servicio no válido.");
    }
    if (Math.abs(lat) > 90 || Math.abs(lng) > 180) {
      throw ApiException.badRequest("BAD_LOCATION", "Coordenadas fuera de rango.");
    }
    return quick.soonest(lat, lng, parsed, Math.clamp(radiusKm, 1, 50));
  }

  /** Sugerencia para repetir el último corte. 204 si no hay historial que sirva. */
  @GetMapping("/me/rebook")
  @SecurityRequirement(name = "bearer")
  public ResponseEntity<QuickBookingService.Rebook> rebook(@AuthenticationPrincipal Jwt jwt) {
    return quick
        .rebook(CurrentUser.id(jwt))
        .map(ResponseEntity::ok)
        .orElseGet(() -> ResponseEntity.noContent().build());
  }

  // ---------- Lista de espera ----------

  public record WaitlistBody(
      @NotNull UUID businessId,
      @NotNull UUID serviceId,
      UUID staffId,
      @NotNull LocalDate day,
      Integer fromMinute,
      Integer toMinute) {}

  @PostMapping("/waitlist")
  @ResponseStatus(HttpStatus.CREATED)
  @SecurityRequirement(name = "bearer")
  public WaitlistService.Entry join(
      @AuthenticationPrincipal Jwt jwt, @Valid @RequestBody WaitlistBody body) {
    return waitlist.join(
        CurrentUser.id(jwt),
        new WaitlistService.JoinRequest(
            body.businessId(),
            body.serviceId(),
            body.staffId(),
            body.day(),
            body.fromMinute(),
            body.toMinute()));
  }

  @GetMapping("/me/waitlist")
  @SecurityRequirement(name = "bearer")
  public List<WaitlistService.Entry> mine(@AuthenticationPrincipal Jwt jwt) {
    return waitlist.mine(CurrentUser.id(jwt));
  }

  @DeleteMapping("/waitlist/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  @SecurityRequirement(name = "bearer")
  public void leave(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
    waitlist.leave(CurrentUser.id(jwt), id);
  }
}
