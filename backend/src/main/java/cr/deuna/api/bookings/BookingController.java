package cr.deuna.api.bookings;

import cr.deuna.api.businesses.Business;
import cr.deuna.api.businesses.BusinessRepository;
import cr.deuna.api.reviews.ReviewRepository;
import cr.deuna.api.reviews.ReviewService;
import cr.deuna.api.scheduling.AvailabilityService;
import cr.deuna.api.config.TimeConfig;
import cr.deuna.api.shared.CurrentUser;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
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
public class BookingController {

  private static final DateTimeFormatter HOUR = DateTimeFormatter.ofPattern("HH:mm");

  private final BookingService bookingService;
  private final AvailabilityService availability;
  private final ReviewService reviewService;
  private final ReviewRepository reviews;
  private final BusinessRepository businesses;
  private final Clock clock;

  public BookingController(
      BookingService bookingService,
      AvailabilityService availability,
      ReviewService reviewService,
      ReviewRepository reviews,
      BusinessRepository businesses,
      Clock clock) {
    this.bookingService = bookingService;
    this.availability = availability;
    this.reviewService = reviewService;
    this.reviews = reviews;
    this.businesses = businesses;
    this.clock = clock;
  }

  // ---------- Disponibilidad (pública) ----------

  public record SlotResponse(Instant startsAt, Instant endsAt, String time, List<UUID> staffIds) {}

  public record AvailabilityResponse(
      LocalDate date,
      UUID serviceId,
      int durationMinutes,
      boolean open,
      List<SlotResponse> slots) {}

  @GetMapping("/businesses/{businessId}/availability")
  public AvailabilityResponse availability(
      @PathVariable UUID businessId,
      @RequestParam UUID serviceId,
      @RequestParam LocalDate date,
      @RequestParam(required = false) UUID staffId) {
    var day = availability.forDay(businessId, serviceId, date, staffId);
    var slots =
        day.slots().stream()
            .map(
                s ->
                    new SlotResponse(
                        s.startsAt(),
                        s.endsAt(),
                        HOUR.format(s.startsAt().atZone(TimeConfig.COSTA_RICA)),
                        s.freeStaffIds()))
            .toList();
    return new AvailabilityResponse(
        date, day.service().getId(), day.service().getDurationMinutes(), day.open(), slots);
  }

  // ---------- Reservas del cliente ----------

  public record HoldBody(
      @NotNull UUID businessId, @NotNull UUID serviceId, UUID staffId, @NotNull Instant startsAt) {}

  public record ConfirmBody(@Size(max = 500) String notes) {}

  public record ReviewBody(
      @Min(value = 1, message = "La calificación va de 1 a 5.")
          @Max(value = 5, message = "La calificación va de 1 a 5.")
          int rating,
      @Size(max = 1000, message = "El comentario es muy largo.") String comment) {}

  public record BookingResponse(
      UUID id,
      BookingStatus status,
      UUID businessId,
      String businessName,
      String businessAddress,
      int accentHue,
      /** Categoría del negocio (barberia, unas…): la app ajusta sus palabras con esto. */
      String categorySlug,
      UUID staffId,
      String staffName,
      UUID serviceId,
      String serviceName,
      long priceCrc,
      int durationMinutes,
      Instant startsAt,
      Instant endsAt,
      Instant holdExpiresAt,
      String notes,
      boolean canCancel,
      boolean canReview,
      boolean reviewed,
      boolean canConfirmAttendance,
      boolean attendanceConfirmed,
      Instant serverTime) {}

  @PostMapping("/bookings/holds")
  @ResponseStatus(HttpStatus.CREATED)
  @SecurityRequirement(name = "bearer")
  public BookingResponse hold(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody HoldBody body) {
    Booking booking =
        bookingService.hold(
            CurrentUser.id(jwt),
            new BookingService.HoldRequest(
                body.businessId(), body.serviceId(), body.staffId(), body.startsAt()));
    return toResponses(List.of(booking)).getFirst();
  }

  @PostMapping("/bookings/{id}/confirm")
  @SecurityRequirement(name = "bearer")
  public BookingResponse confirm(
      @AuthenticationPrincipal Jwt jwt,
      @PathVariable UUID id,
      @Valid @RequestBody(required = false) ConfirmBody body) {
    String notes = body == null ? null : body.notes();
    return toResponses(List.of(bookingService.confirm(CurrentUser.id(jwt), id, notes))).getFirst();
  }

  @DeleteMapping("/bookings/{id}/hold")
  @SecurityRequirement(name = "bearer")
  public BookingResponse release(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
    return toResponses(List.of(bookingService.release(CurrentUser.id(jwt), id))).getFirst();
  }

  @PostMapping("/bookings/{id}/cancel")
  @SecurityRequirement(name = "bearer")
  public BookingResponse cancel(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
    return toResponses(List.of(bookingService.cancel(CurrentUser.id(jwt), id))).getFirst();
  }

  /** "Sí voy": el cliente confirma que llega (desde el recordatorio). */
  @PostMapping("/bookings/{id}/attendance")
  @SecurityRequirement(name = "bearer")
  public BookingResponse confirmAttendance(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
    return toResponses(List.of(bookingService.confirmAttendance(CurrentUser.id(jwt), id))).getFirst();
  }

  @GetMapping("/bookings/{id}")
  @SecurityRequirement(name = "bearer")
  public BookingResponse get(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
    return toResponses(List.of(bookingService.myBooking(CurrentUser.id(jwt), id))).getFirst();
  }

  @GetMapping("/me/bookings")
  @SecurityRequirement(name = "bearer")
  public List<BookingResponse> mine(@AuthenticationPrincipal Jwt jwt) {
    return toResponses(bookingService.myBookings(CurrentUser.id(jwt)));
  }

  @PostMapping("/bookings/{id}/review")
  @ResponseStatus(HttpStatus.CREATED)
  @SecurityRequirement(name = "bearer")
  public BookingResponse review(
      @AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ReviewBody body) {
    UUID customerId = CurrentUser.id(jwt);
    reviewService.create(customerId, id, body.rating(), body.comment());
    return toResponses(List.of(bookingService.myBooking(customerId, id))).getFirst();
  }

  private List<BookingResponse> toResponses(List<Booking> list) {
    if (list.isEmpty()) {
      return List.of();
    }
    Instant now = clock.instant();
    Set<UUID> businessIds = list.stream().map(Booking::getBusinessId).collect(Collectors.toSet());
    Map<UUID, Business> byId =
        businesses.findByIdIn(businessIds).stream()
            .collect(Collectors.toMap(Business::getId, Function.identity()));
    Set<UUID> reviewed =
        new HashSet<>(reviews.findReviewedBookingIds(list.stream().map(Booking::getId).toList()));
    return list.stream()
        .map(
            b -> {
              Business business = byId.get(b.getBusinessId());
              boolean isReviewed = reviewed.contains(b.getId());
              return new BookingResponse(
                  b.getId(),
                  b.getStatus(),
                  b.getBusinessId(),
                  business.getName(),
                  business.getAddress(),
                  business.getAccentHue(),
                  business.getCategorySlug(),
                  b.getStaffId(),
                  b.getStaffName(),
                  b.getServiceId(),
                  b.getServiceName(),
                  b.getPriceCrc(),
                  b.getDurationMinutes(),
                  b.getStartsAt(),
                  b.getEndsAt(),
                  b.getHoldExpiresAt(),
                  b.getNotes(),
                  b.canBeCancelledBy(now),
                  b.getStatus() == BookingStatus.COMPLETED && !isReviewed,
                  isReviewed,
                  b.getStatus() == BookingStatus.CONFIRMED
                      && b.getAttendanceConfirmedAt() == null
                      && now.isBefore(b.getStartsAt()),
                  b.getAttendanceConfirmedAt() != null,
                  now);
            })
        .toList();
  }
}
