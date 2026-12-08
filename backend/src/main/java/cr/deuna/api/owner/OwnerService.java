package cr.deuna.api.owner;

import cr.deuna.api.billing.CommissionService;
import cr.deuna.api.bookings.Booking;
import cr.deuna.api.bookings.BookingNotifier;
import cr.deuna.api.bookings.BookingRepository;
import cr.deuna.api.bookings.BookingStatus;
import cr.deuna.api.businesses.Business;
import cr.deuna.api.businesses.BusinessHours;
import cr.deuna.api.businesses.BusinessHoursRepository;
import cr.deuna.api.businesses.BusinessPhoto;
import cr.deuna.api.businesses.BusinessPhotoRepository;
import cr.deuna.api.businesses.BusinessRepository;
import cr.deuna.api.businesses.ServiceKind;
import cr.deuna.api.businesses.ServiceOffering;
import cr.deuna.api.businesses.ServiceOfferingRepository;
import cr.deuna.api.businesses.StaffMember;
import cr.deuna.api.businesses.StaffRepository;
import cr.deuna.api.config.DeunaProperties;
import cr.deuna.api.config.TimeConfig;
import cr.deuna.api.storage.ImageStorage;
import cr.deuna.api.storage.ImageValidator;
import cr.deuna.api.shared.ApiException;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.util.EnumSet;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Operaciones del panel del negocio. Todo parte de {@link #requireBusiness(UUID)}: el dueño
 * solo llega a su propio establecimiento, y cada recurso se verifica contra ese negocio.
 */
@Service
public class OwnerService {

  private static final Logger log = LoggerFactory.getLogger(OwnerService.class);

  private final BusinessRepository businesses;
  private final BusinessHoursRepository hours;
  private final ServiceOfferingRepository services;
  private final StaffRepository staff;
  private final BookingRepository bookings;
  private final JdbcClient jdbc;
  private final BusinessPhotoRepository photos;
  private final ImageStorage imageStorage;
  private final DeunaProperties properties;
  private final CommissionService commissions;
  private final BookingNotifier notifier;
  private final Clock clock;

  public OwnerService(
      BusinessRepository businesses,
      BusinessHoursRepository hours,
      ServiceOfferingRepository services,
      StaffRepository staff,
      BookingRepository bookings,
      JdbcClient jdbc,
      BusinessPhotoRepository photos,
      ImageStorage imageStorage,
      DeunaProperties properties,
      CommissionService commissions,
      BookingNotifier notifier,
      Clock clock) {
    this.businesses = businesses;
    this.hours = hours;
    this.services = services;
    this.staff = staff;
    this.bookings = bookings;
    this.jdbc = jdbc;
    this.photos = photos;
    this.imageStorage = imageStorage;
    this.properties = properties;
    this.commissions = commissions;
    this.notifier = notifier;
    this.clock = clock;
  }

  // ---------- Fotos ----------

  @Transactional
  public BusinessPhoto addPhoto(UUID ownerId, byte[] data, String caption) {
    Business business = requireBusiness(ownerId);
    int max = properties.storage().maxPhotosPerBusiness();
    long current = photos.countByBusinessId(business.getId());
    if (current >= max) {
      throw ApiException.conflict(
          "TOO_MANY_PHOTOS", "Podés tener hasta " + max + " fotos. Borrá alguna primero.");
    }
    String contentType = ImageValidator.detect(data);
    var stored = imageStorage.store(data, contentType, "negocios/" + business.getId());
    String clean = caption == null || caption.isBlank() ? "Foto" : caption.trim();
    if (clean.length() > 120) {
      clean = clean.substring(0, 120);
    }
    return photos.save(
        new BusinessPhoto(business.getId(), stored.url(), clean, (int) current, stored.key()));
  }

  @Transactional
  public void deletePhoto(UUID ownerId, UUID photoId) {
    Business business = requireBusiness(ownerId);
    BusinessPhoto photo =
        photos.findById(photoId).orElseThrow(() -> ApiException.notFound("La foto"));
    if (!photo.getBusinessId().equals(business.getId())) {
      log.warn("Acceso denegado: dueño {} intentó borrar la foto {}", ownerId, photoId);
      throw ApiException.forbidden();
    }
    photos.delete(photo);
    if (photo.getStorageKey() != null) {
      try {
        imageStorage.delete(photo.getStorageKey());
      } catch (RuntimeException e) {
        // La foto ya no aparece en DEUNA; un archivo huérfano en el proveedor no es un riesgo.
        log.warn("No se pudo borrar la imagen {} del almacenamiento: {}", photoId, e.getMessage());
      }
    }
  }

  public Business requireBusiness(UUID ownerId) {
    return businesses
        .findFirstByOwnerIdAndDeletedAtIsNullOrderByCreatedAtAsc(ownerId)
        .orElseThrow(
            () -> ApiException.notFound("Un establecimiento asociado a tu cuenta"));
  }

  // ---------- Datos del negocio y horario ----------

  public record BusinessInfo(
      String name,
      String description,
      String phone,
      String address,
      String district,
      String canton,
      String province,
      double latitude,
      double longitude) {}

  @Transactional
  public Business updateInfo(UUID ownerId, BusinessInfo info) {
    Business business = requireBusiness(ownerId);
    business.updateInfo(
        info.name(),
        info.description(),
        info.phone(),
        info.address(),
        info.district(),
        info.canton(),
        info.province(),
        info.latitude(),
        info.longitude());
    return business;
  }

  public record DayHours(int dayOfWeek, int openMinute, int closeMinute) {}

  /** Reemplaza el horario semanal. Los días que no vienen quedan cerrados. */
  @Transactional
  public List<BusinessHours> replaceHours(UUID ownerId, List<DayHours> days) {
    Business business = requireBusiness(ownerId);
    Set<Integer> seen = new HashSet<>();
    for (DayHours day : days) {
      if (day.dayOfWeek() < 1 || day.dayOfWeek() > 7 || !seen.add(day.dayOfWeek())) {
        throw ApiException.badRequest("BAD_HOURS", "Cada día (1 a 7) puede aparecer una sola vez.");
      }
      if (day.openMinute() < 0 || day.closeMinute() > 1440 || day.closeMinute() <= day.openMinute()) {
        throw ApiException.badRequest(
            "BAD_HOURS", "La hora de cierre debe ser posterior a la de apertura.");
      }
    }
    hours.deleteAllForBusiness(business.getId());
    List<BusinessHours> saved =
        days.stream()
            .map(
                d ->
                    new BusinessHours(
                        business.getId(), d.dayOfWeek(), d.openMinute(), d.closeMinute()))
            .toList();
    return hours.saveAll(saved);
  }

  public List<BusinessHours> hoursOf(UUID businessId) {
    return hours.findByBusinessIdOrderByDayOfWeekAsc(businessId);
  }

  // ---------- Servicios ----------

  public record ServiceInput(
      String name,
      String description,
      int durationMinutes,
      long priceCrc,
      boolean active,
      ServiceKind kind) {}

  public List<ServiceOffering> servicesOf(UUID businessId) {
    return services.findByBusinessIdAndDeletedAtIsNullOrderByPositionAscNameAsc(businessId);
  }

  /** Un salón de uñas no puede marcar un servicio como "Fade", ni una barbería como "Pedicura". */
  private static void checkKind(Business business, ServiceKind kind) {
    if (kind != null && !kind.fits(business.getCategorySlug())) {
      throw ApiException.badRequest(
          "KIND_NOT_IN_CATEGORY", "Ese tipo de servicio no corresponde a tu tipo de negocio.");
    }
  }

  @Transactional
  public ServiceOffering createService(UUID ownerId, ServiceInput input) {
    Business business = requireBusiness(ownerId);
    checkKind(business, input.kind());
    int position = (int) services.countByBusinessIdAndDeletedAtIsNull(business.getId());
    var service =
        new ServiceOffering(
            business.getId(),
            input.name(),
            input.description(),
            input.durationMinutes(),
            input.priceCrc(),
            position,
            clock.instant());
    service.update(
        input.name(), input.description(), input.durationMinutes(), input.priceCrc(), input.active());
    service.setKind(input.kind());
    return services.save(service);
  }

  @Transactional
  public ServiceOffering updateService(UUID ownerId, UUID serviceId, ServiceInput input) {
    ServiceOffering service = requireOwnService(ownerId, serviceId);
    checkKind(requireBusiness(ownerId), input.kind());
    service.update(
        input.name(), input.description(), input.durationMinutes(), input.priceCrc(), input.active());
    service.setKind(input.kind());
    return service;
  }

  @Transactional
  public void deleteService(UUID ownerId, UUID serviceId) {
    requireOwnService(ownerId, serviceId).delete(clock.instant());
  }

  // ---------- Personal ----------

  public record StaffInput(String displayName, String specialty, String bio, boolean active) {}

  public List<StaffMember> staffOf(UUID businessId) {
    return staff.findByBusinessIdAndDeletedAtIsNullOrderByPositionAscDisplayNameAsc(businessId);
  }

  @Transactional
  public StaffMember createStaff(UUID ownerId, StaffInput input) {
    Business business = requireBusiness(ownerId);
    int position = (int) staff.countByBusinessIdAndDeletedAtIsNull(business.getId());
    var member =
        new StaffMember(
            business.getId(),
            input.displayName(),
            input.specialty(),
            input.bio(),
            position,
            clock.instant());
    member.update(input.displayName(), input.specialty(), input.bio(), input.active());
    return staff.save(member);
  }

  @Transactional
  public StaffMember updateStaff(UUID ownerId, UUID staffId, StaffInput input) {
    StaffMember member = requireOwnStaff(ownerId, staffId);
    member.update(input.displayName(), input.specialty(), input.bio(), input.active());
    return member;
  }

  @Transactional
  public void deleteStaff(UUID ownerId, UUID staffId) {
    requireOwnStaff(ownerId, staffId).delete(clock.instant());
  }

  // ---------- Reservas ----------

  /** Agenda de un día (hora de Costa Rica), sin las retenciones vencidas. */
  @Transactional(readOnly = true)
  public List<Booking> bookingsOn(UUID ownerId, LocalDate date) {
    Business business = requireBusiness(ownerId);
    Instant from = date.atStartOfDay(TimeConfig.COSTA_RICA).toInstant();
    Instant to = date.plusDays(1).atStartOfDay(TimeConfig.COSTA_RICA).toInstant();
    Instant now = clock.instant();
    return bookings
        .findByBusinessIdAndStartsAtGreaterThanEqualAndStartsAtLessThanOrderByStartsAtAsc(
            business.getId(), from, to)
        .stream()
        .filter(b -> b.getStatus() != BookingStatus.EXPIRED)
        .filter(b -> b.getStatus() != BookingStatus.HELD || b.isHoldActive(now))
        .toList();
  }

  /** Solicitudes que esperan respuesta del negocio (de hoy en adelante). */
  @Transactional(readOnly = true)
  public List<Booking> pending(UUID ownerId) {
    Business business = requireBusiness(ownerId);
    Instant todayStart =
        LocalDate.now(clock.withZone(TimeConfig.COSTA_RICA))
            .atStartOfDay(TimeConfig.COSTA_RICA)
            .toInstant();
    return bookings.findByBusinessIdAndStatusAndStartsAtGreaterThanEqualOrderByStartsAtAsc(
        business.getId(), BookingStatus.PENDING, todayStart);
  }

  public enum BookingAction {
    ACCEPT,
    REJECT,
    COMPLETE,
    CANCEL,
    NO_SHOW
  }

  @Transactional
  public Booking act(UUID ownerId, UUID bookingId, BookingAction action) {
    Business business = requireBusiness(ownerId);
    Booking booking =
        bookings.findById(bookingId).orElseThrow(() -> ApiException.notFound("La reserva"));
    if (!booking.getBusinessId().equals(business.getId())) {
      log.warn(
          "Acceso denegado: dueño {} intentó {} la reserva {} de otro negocio",
          ownerId,
          action,
          bookingId);
      throw ApiException.forbidden();
    }
    Instant now = clock.instant();
    switch (action) {
      case ACCEPT -> {
        booking.accept(now);
        notifier.accepted(booking);
      }
      case REJECT -> {
        booking.reject(now);
        notifier.rejected(booking);
      }
      case COMPLETE -> {
        booking.complete(now);
        commissions.settle(booking);
      }
      case CANCEL -> {
        booking.cancel(now);
        notifier.cancelledByBusiness(booking);
      }
      case NO_SHOW -> booking.markNoShow(now);
    }
    log.info("Reserva {} → {} por el negocio {}", bookingId, booking.getStatus(), business.getId());
    return booking;
  }

  // ---------- Estadísticas ----------

  /**
   * Indicadores del panel. {@code monthCommissionCrc} es lo que el negocio le debe a DEUNA
   * (comisión menos subsidio); {@code monthSubsidyCrc} es lo que cubrió la promoción.
   */
  public record Stats(
      long todayBookings,
      long pendingRequests,
      long next7DaysBookings,
      long monthCompleted,
      long monthRevenueCrc,
      int commissionBasisPoints,
      long monthCommissionCrc,
      long monthSubsidized,
      long monthSubsidyCrc,
      long monthNoShows,
      Double ratingAverage,
      int ratingCount) {}

  @Transactional(readOnly = true)
  public Stats stats(UUID ownerId) {
    Business business = requireBusiness(ownerId);
    UUID id = business.getId();
    LocalDate today = LocalDate.now(clock.withZone(TimeConfig.COSTA_RICA));
    Instant todayStart = today.atStartOfDay(TimeConfig.COSTA_RICA).toInstant();
    Instant tomorrow = today.plusDays(1).atStartOfDay(TimeConfig.COSTA_RICA).toInstant();
    Instant in7Days = today.plusDays(7).atStartOfDay(TimeConfig.COSTA_RICA).toInstant();
    Instant monthStart = today.withDayOfMonth(1).atStartOfDay(TimeConfig.COSTA_RICA).toInstant();
    Instant nextMonth =
        today.withDayOfMonth(1).plusMonths(1).atStartOfDay(TimeConfig.COSTA_RICA).toInstant();

    var live = EnumSet.of(BookingStatus.PENDING, BookingStatus.CONFIRMED, BookingStatus.COMPLETED);
    long revenue = bookings.completedRevenue(id, monthStart, nextMonth);
    int commissionBp = commissions.commissionBasisPoints();
    long[] billing =
        jdbc.sql(
                """
                SELECT coalesce(sum(coalesce(commission_crc, 0) - subsidy_crc), 0) AS owed,
                       count(*) FILTER (WHERE subsidized) AS subsidized,
                       coalesce(sum(subsidy_crc), 0) AS subsidy
                FROM bookings
                WHERE business_id = :b AND status = 'COMPLETED'
                  AND starts_at >= :from AND starts_at < :to
                """)
            .param("b", id)
            .param("from", java.sql.Timestamp.from(monthStart))
            .param("to", java.sql.Timestamp.from(nextMonth))
            .query((rs, i) -> new long[] {rs.getLong("owed"), rs.getLong("subsidized"), rs.getLong("subsidy")})
            .single();
    return new Stats(
        bookings.countInRange(id, live, todayStart, tomorrow),
        bookings
            .findByBusinessIdAndStatusAndStartsAtGreaterThanEqualOrderByStartsAtAsc(
                id, BookingStatus.PENDING, todayStart)
            .size(),
        bookings.countInRange(id, live, todayStart, in7Days),
        bookings.countInRange(id, EnumSet.of(BookingStatus.COMPLETED), monthStart, nextMonth),
        revenue,
        commissionBp,
        billing[0],
        billing[1],
        billing[2],
        bookings.countInRange(id, EnumSet.of(BookingStatus.NO_SHOW), monthStart, nextMonth),
        business.ratingAverage(),
        business.getRatingCount());
  }

  private ServiceOffering requireOwnService(UUID ownerId, UUID serviceId) {
    Business business = requireBusiness(ownerId);
    ServiceOffering service =
        services
            .findById(serviceId)
            .filter(s -> s.getDeletedAt() == null)
            .orElseThrow(() -> ApiException.notFound("El servicio"));
    if (!service.getBusinessId().equals(business.getId())) {
      log.warn("Acceso denegado: dueño {} intentó tocar el servicio {}", ownerId, serviceId);
      throw ApiException.forbidden();
    }
    return service;
  }

  private StaffMember requireOwnStaff(UUID ownerId, UUID staffId) {
    Business business = requireBusiness(ownerId);
    StaffMember member =
        staff
            .findById(staffId)
            .filter(s -> s.getDeletedAt() == null)
            .orElseThrow(() -> ApiException.notFound("El barbero"));
    if (!member.getBusinessId().equals(business.getId())) {
      log.warn("Acceso denegado: dueño {} intentó tocar al barbero {}", ownerId, staffId);
      throw ApiException.forbidden();
    }
    return member;
  }
}
