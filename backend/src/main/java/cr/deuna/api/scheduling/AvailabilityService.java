package cr.deuna.api.scheduling;

import cr.deuna.api.bookings.Booking;
import cr.deuna.api.bookings.BookingRepository;
import cr.deuna.api.bookings.BookingStatus;
import cr.deuna.api.businesses.Business;
import cr.deuna.api.businesses.BusinessHoursRepository;
import cr.deuna.api.businesses.BusinessRepository;
import cr.deuna.api.businesses.ServiceOffering;
import cr.deuna.api.businesses.ServiceOfferingRepository;
import cr.deuna.api.businesses.StaffMember;
import cr.deuna.api.businesses.StaffRepository;
import cr.deuna.api.config.DeunaProperties;
import cr.deuna.api.config.TimeConfig;
import cr.deuna.api.scheduling.SlotCalculator.Interval;
import cr.deuna.api.scheduling.SlotCalculator.OpeningWindow;
import cr.deuna.api.scheduling.SlotCalculator.Slot;
import cr.deuna.api.shared.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Disponibilidad de un establecimiento para un servicio y un día. */
@Service
public class AvailabilityService {

  private final BusinessRepository businesses;
  private final ServiceOfferingRepository services;
  private final StaffRepository staff;
  private final BusinessHoursRepository hours;
  private final BookingRepository bookings;
  private final DeunaProperties.Booking config;
  private final Clock clock;

  public AvailabilityService(
      BusinessRepository businesses,
      ServiceOfferingRepository services,
      StaffRepository staff,
      BusinessHoursRepository hours,
      BookingRepository bookings,
      DeunaProperties properties,
      Clock clock) {
    this.businesses = businesses;
    this.services = services;
    this.staff = staff;
    this.hours = hours;
    this.bookings = bookings;
    this.config = properties.booking();
    this.clock = clock;
  }

  public record DayAvailability(
      LocalDate date, ServiceOffering service, boolean open, List<Slot> slots) {}

  @Transactional(readOnly = true)
  public DayAvailability forDay(UUID businessId, UUID serviceId, LocalDate date, UUID staffId) {
    Business business =
        businesses
            .findById(businessId)
            .filter(Business::isVisible)
            .orElseThrow(() -> ApiException.notFound("El establecimiento"));
    ServiceOffering service = requireBookableService(business.getId(), serviceId);
    validateDate(date);

    List<StaffMember> candidates = bookableStaff(business.getId(), staffId);
    var window =
        hours
            .findByBusinessIdAndDayOfWeek(business.getId(), date.getDayOfWeek().getValue())
            .map(h -> new OpeningWindow(h.getOpenMinute(), h.getCloseMinute()))
            .orElse(null);
    if (window == null || candidates.isEmpty()) {
      return new DayAvailability(date, service, window != null, List.of());
    }

    Instant now = clock.instant();
    Instant dayStart = date.atStartOfDay(TimeConfig.COSTA_RICA).toInstant();
    Instant dayEnd = dayStart.plus(Duration.ofMinutes(window.closeMinute()));
    List<UUID> staffIds = candidates.stream().map(StaffMember::getId).toList();
    Map<UUID, List<Interval>> busy =
        bookings.findOccupying(staffIds, dayStart, dayEnd, BookingStatus.OCCUPYING, now).stream()
            .collect(
                Collectors.groupingBy(
                    Booking::getStaffId,
                    Collectors.mapping(
                        b -> new Interval(b.getStartsAt(), b.getEndsAt()), Collectors.toList())));

    List<Slot> slots =
        SlotCalculator.compute(
            date,
            TimeConfig.COSTA_RICA,
            window,
            service.getDurationMinutes(),
            config.slotStepMinutes(),
            staffIds,
            busy,
            now.plus(Duration.ofMinutes(config.minLeadMinutes())));
    return new DayAvailability(date, service, true, slots);
  }

  public ServiceOffering requireBookableService(UUID businessId, UUID serviceId) {
    return services
        .findById(serviceId)
        .filter(s -> s.getBusinessId().equals(businessId) && s.isBookable())
        .orElseThrow(() -> ApiException.notFound("El servicio"));
  }

  /** Barberos reservables, en el orden del negocio; si se pide uno, solo ese. */
  public List<StaffMember> bookableStaff(UUID businessId, UUID staffId) {
    List<StaffMember> all =
        staff.findByBusinessIdAndDeletedAtIsNullOrderByPositionAscDisplayNameAsc(businessId).stream()
            .filter(StaffMember::isBookable)
            .toList();
    if (staffId == null) {
      return all;
    }
    return all.stream()
        .filter(s -> s.getId().equals(staffId))
        .findFirst()
        .map(List::of)
        .orElseThrow(() -> ApiException.notFound("El barbero"));
  }

  private void validateDate(LocalDate date) {
    LocalDate today = LocalDate.now(clock.withZone(TimeConfig.COSTA_RICA));
    if (date.isBefore(today)) {
      throw ApiException.badRequest("DATE_IN_PAST", "Elegí una fecha de hoy en adelante.");
    }
    if (date.isAfter(today.plusDays(config.maxDaysAhead()))) {
      throw ApiException.badRequest(
          "DATE_TOO_FAR",
          "Solo se puede reservar hasta " + config.maxDaysAhead() + " días adelante.");
    }
  }
}
