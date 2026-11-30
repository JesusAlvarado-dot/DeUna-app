package cr.deuna.api.owner;

import cr.deuna.api.bookings.Booking;
import cr.deuna.api.bookings.BookingRepository;
import cr.deuna.api.bookings.BookingStatus;
import cr.deuna.api.businesses.ServiceKind;
import cr.deuna.api.businesses.Business;
import cr.deuna.api.businesses.BusinessHours;
import cr.deuna.api.businesses.BusinessPhotoRepository;
import cr.deuna.api.businesses.ServiceOffering;
import cr.deuna.api.businesses.StaffMember;
import cr.deuna.api.config.TimeConfig;
import cr.deuna.api.owner.OwnerService.BookingAction;
import cr.deuna.api.shared.ApiException;
import cr.deuna.api.shared.CurrentUser;
import cr.deuna.api.users.User;
import cr.deuna.api.users.UserRepository;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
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

/** Panel del negocio (rol BUSINESS_OWNER). Ver {@link OwnerService} para el control de acceso. */
@RestController
@RequestMapping("/api/v1/owner")
@SecurityRequirement(name = "bearer")
public class OwnerController {

  private final OwnerService owner;
  private final BusinessPhotoRepository photos;
  private final UserRepository users;
  private final BookingRepository bookingRepository;
  private final Clock clock;

  public OwnerController(
      OwnerService owner,
      BusinessPhotoRepository photos,
      UserRepository users,
      BookingRepository bookingRepository,
      Clock clock) {
    this.owner = owner;
    this.photos = photos;
    this.users = users;
    this.bookingRepository = bookingRepository;
    this.clock = clock;
  }

  // ---------- DTOs ----------

  public record HoursDto(int dayOfWeek, int openMinute, int closeMinute) {}

  public record ServiceDto(
      UUID id,
      String name,
      String description,
      int durationMinutes,
      long priceCrc,
      boolean active,
      ServiceKind kind) {}

  public record StaffDto(
      UUID id, String displayName, String specialty, String bio, boolean active) {}

  public record PhotoDto(UUID id, String url, String caption) {}

  public record OwnerBusinessResponse(
      UUID id,
      String name,
      String categorySlug,
      String status,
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
      List<HoursDto> hours,
      List<ServiceDto> services,
      List<StaffDto> staff,
      List<PhotoDto> photos) {}

  public record UpdateBusinessBody(
      @NotBlank(message = "El nombre es obligatorio.") @Size(max = 120) String name,
      @Size(max = 2000) String description,
      @Size(max = 30) String phone,
      @NotBlank(message = "La dirección es obligatoria.") @Size(max = 250) String address,
      @Size(max = 80) String district,
      @Size(max = 80) String canton,
      @Size(max = 80) String province,
      @NotNull @DecimalMin("-90") @DecimalMax("90") Double latitude,
      @NotNull @DecimalMin("-180") @DecimalMax("180") Double longitude) {}

  public record HoursBody(@NotNull @Valid List<HoursDto> days) {}

  public record ServiceBody(
      @NotBlank(message = "El nombre es obligatorio.") @Size(max = 120) String name,
      @Size(max = 500) String description,
      @Min(value = 5, message = "La duración mínima es 5 minutos.")
          @Max(value = 480, message = "La duración máxima es 8 horas.")
          int durationMinutes,
      @Min(value = 0, message = "El precio no puede ser negativo.")
          @Max(value = 10_000_000, message = "El precio es demasiado alto.")
          long priceCrc,
      Boolean active,
      ServiceKind kind) {}

  public record StaffBody(
      @NotBlank(message = "El nombre es obligatorio.") @Size(max = 80) String displayName,
      @Size(max = 120) String specialty,
      @Size(max = 500) String bio,
      Boolean active) {}

  public record OwnerBookingDto(
      UUID id,
      BookingStatus status,
      String customerName,
      String customerPhone,
      UUID staffId,
      String staffName,
      String serviceName,
      long priceCrc,
      int durationMinutes,
      Instant startsAt,
      Instant endsAt,
      Instant holdExpiresAt,
      String notes,
      boolean attendanceConfirmed,
      long customerNoShows,
      Long commissionCrc,
      boolean subsidized) {}

  // ---------- Negocio ----------

  @GetMapping("/business")
  @Transactional(readOnly = true)
  public OwnerBusinessResponse business(@AuthenticationPrincipal Jwt jwt) {
    return toBusinessResponse(owner.requireBusiness(CurrentUser.id(jwt)));
  }

  @PutMapping("/business")
  @Transactional
  public OwnerBusinessResponse updateBusiness(
      @AuthenticationPrincipal Jwt jwt, @Valid @RequestBody UpdateBusinessBody body) {
    Business business =
        owner.updateInfo(
            CurrentUser.id(jwt),
            new OwnerService.BusinessInfo(
                body.name(),
                body.description(),
                body.phone(),
                body.address(),
                body.district(),
                body.canton(),
                body.province(),
                body.latitude(),
                body.longitude()));
    return toBusinessResponse(business);
  }

  @PutMapping("/hours")
  public List<HoursDto> replaceHours(
      @AuthenticationPrincipal Jwt jwt, @Valid @RequestBody HoursBody body) {
    var saved =
        owner.replaceHours(
            CurrentUser.id(jwt),
            body.days().stream()
                .map(d -> new OwnerService.DayHours(d.dayOfWeek(), d.openMinute(), d.closeMinute()))
                .toList());
    return saved.stream().map(OwnerController::toHoursDto).toList();
  }

  // ---------- Fotos ----------

  @PostMapping(value = "/photos", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
  @ResponseStatus(HttpStatus.CREATED)
  public PhotoDto uploadPhoto(
      @AuthenticationPrincipal Jwt jwt,
      @RequestPart("file") MultipartFile file,
      @RequestParam(required = false) String caption)
      throws java.io.IOException {
    var photo = owner.addPhoto(CurrentUser.id(jwt), file.getBytes(), caption);
    return new PhotoDto(photo.getId(), photo.getUrl(), photo.getCaption());
  }

  @DeleteMapping("/photos/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void deletePhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
    owner.deletePhoto(CurrentUser.id(jwt), id);
  }

  // ---------- Servicios ----------

  @PostMapping("/services")
  @ResponseStatus(HttpStatus.CREATED)
  public ServiceDto createService(
      @AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ServiceBody body) {
    return toServiceDto(owner.createService(CurrentUser.id(jwt), toServiceInput(body)));
  }

  @PutMapping("/services/{id}")
  public ServiceDto updateService(
      @AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ServiceBody body) {
    return toServiceDto(owner.updateService(CurrentUser.id(jwt), id, toServiceInput(body)));
  }

  @DeleteMapping("/services/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void deleteService(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
    owner.deleteService(CurrentUser.id(jwt), id);
  }

  // ---------- Personal ----------

  @PostMapping("/staff")
  @ResponseStatus(HttpStatus.CREATED)
  public StaffDto createStaff(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody StaffBody body) {
    return toStaffDto(owner.createStaff(CurrentUser.id(jwt), toStaffInput(body)));
  }

  @PutMapping("/staff/{id}")
  public StaffDto updateStaff(
      @AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody StaffBody body) {
    return toStaffDto(owner.updateStaff(CurrentUser.id(jwt), id, toStaffInput(body)));
  }

  @DeleteMapping("/staff/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void deleteStaff(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
    owner.deleteStaff(CurrentUser.id(jwt), id);
  }

  // ---------- Reservas ----------

  @GetMapping("/bookings")
  public List<OwnerBookingDto> bookings(
      @AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) LocalDate date) {
    LocalDate day = date == null ? LocalDate.now(clock.withZone(TimeConfig.COSTA_RICA)) : date;
    return toBookingDtos(owner.bookingsOn(CurrentUser.id(jwt), day));
  }

  @GetMapping("/bookings/pending")
  public List<OwnerBookingDto> pending(@AuthenticationPrincipal Jwt jwt) {
    return toBookingDtos(owner.pending(CurrentUser.id(jwt)));
  }

  /** {@code action}: accept | reject | complete | cancel. */
  @PostMapping("/bookings/{id}/{action}")
  public OwnerBookingDto act(
      @AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable String action) {
    BookingAction parsed;
    try {
      parsed = BookingAction.valueOf(action.toUpperCase(Locale.ROOT));
    } catch (IllegalArgumentException e) {
      throw ApiException.badRequest("BAD_ACTION", "Acción no válida.");
    }
    return toBookingDtos(List.of(owner.act(CurrentUser.id(jwt), id, parsed))).getFirst();
  }

  @GetMapping("/stats")
  public OwnerService.Stats stats(@AuthenticationPrincipal Jwt jwt) {
    return owner.stats(CurrentUser.id(jwt));
  }

  // ---------- Mapeos ----------

  private OwnerBusinessResponse toBusinessResponse(Business b) {
    return new OwnerBusinessResponse(
        b.getId(),
        b.getName(),
        b.getCategorySlug(),
        b.getStatus().name(),
        b.getDescription(),
        b.getPhone(),
        b.getAddress(),
        b.getDistrict(),
        b.getCanton(),
        b.getProvince(),
        b.getLatitude(),
        b.getLongitude(),
        b.ratingAverage(),
        b.getRatingCount(),
        b.getAccentHue(),
        owner.hoursOf(b.getId()).stream().map(OwnerController::toHoursDto).toList(),
        owner.servicesOf(b.getId()).stream().map(OwnerController::toServiceDto).toList(),
        owner.staffOf(b.getId()).stream().map(OwnerController::toStaffDto).toList(),
        photos.findByBusinessIdOrderByPositionAsc(b.getId()).stream()
            .map(p -> new PhotoDto(p.getId(), p.getUrl(), p.getCaption()))
            .toList());
  }

  private List<OwnerBookingDto> toBookingDtos(List<Booking> list) {
    Set<UUID> customerIds = list.stream().map(Booking::getCustomerId).collect(Collectors.toSet());
    Map<UUID, User> customers =
        users.findAllById(customerIds).stream()
            .collect(Collectors.toMap(User::getId, Function.identity()));
    // Cuántas veces no llegó cada cliente (a cualquier negocio): ayuda a decidir si aceptar.
    Map<UUID, Long> noShows =
        customerIds.stream()
            .collect(
                Collectors.toMap(
                    Function.identity(),
                    id -> bookingRepository.countByCustomerIdAndStatus(id, BookingStatus.NO_SHOW)));
    return list.stream()
        .map(
            b -> {
              User customer = customers.get(b.getCustomerId());
              return new OwnerBookingDto(
                  b.getId(),
                  b.getStatus(),
                  customer == null ? "Cliente" : customer.getFullName(),
                  customer == null ? null : customer.getPhone(),
                  b.getStaffId(),
                  b.getStaffName(),
                  b.getServiceName(),
                  b.getPriceCrc(),
                  b.getDurationMinutes(),
                  b.getStartsAt(),
                  b.getEndsAt(),
                  b.getHoldExpiresAt(),
                  b.getNotes(),
                  b.getAttendanceConfirmedAt() != null,
                  noShows.getOrDefault(b.getCustomerId(), 0L),
                  b.getCommissionCrc(),
                  b.isSubsidized());
            })
        .toList();
  }

  private static HoursDto toHoursDto(BusinessHours h) {
    return new HoursDto(h.getDayOfWeek(), h.getOpenMinute(), h.getCloseMinute());
  }

  private static ServiceDto toServiceDto(ServiceOffering s) {
    return new ServiceDto(
        s.getId(),
        s.getName(),
        s.getDescription(),
        s.getDurationMinutes(),
        s.getPriceCrc(),
        s.isActive(),
        s.getKind());
  }

  private static StaffDto toStaffDto(StaffMember s) {
    return new StaffDto(s.getId(), s.getDisplayName(), s.getSpecialty(), s.getBio(), s.isActive());
  }

  private static OwnerService.ServiceInput toServiceInput(ServiceBody body) {
    return new OwnerService.ServiceInput(
        body.name(),
        body.description(),
        body.durationMinutes(),
        body.priceCrc(),
        body.active() == null || body.active(),
        body.kind());
  }

  private static OwnerService.StaffInput toStaffInput(StaffBody body) {
    return new OwnerService.StaffInput(
        body.displayName(), body.specialty(), body.bio(), body.active() == null || body.active());
  }
}
