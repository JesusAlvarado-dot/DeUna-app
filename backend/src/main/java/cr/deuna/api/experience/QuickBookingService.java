package cr.deuna.api.experience;

import cr.deuna.api.bookings.Booking;
import cr.deuna.api.bookings.BookingRepository;
import cr.deuna.api.bookings.BookingStatus;
import cr.deuna.api.businesses.Business;
import cr.deuna.api.businesses.BusinessQueryService;
import cr.deuna.api.businesses.BusinessQueryService.BusinessSummary;
import cr.deuna.api.businesses.BusinessQueryService.SearchCriteria;
import cr.deuna.api.businesses.BusinessQueryService.Sort;
import cr.deuna.api.businesses.BusinessRepository;
import cr.deuna.api.businesses.ServiceKind;
import cr.deuna.api.businesses.ServiceOffering;
import cr.deuna.api.businesses.ServiceOfferingRepository;
import cr.deuna.api.config.DeunaProperties;
import cr.deuna.api.config.TimeConfig;
import cr.deuna.api.scheduling.AvailabilityService;
import cr.deuna.api.scheduling.SlotCalculator.Slot;
import cr.deuna.api.shared.ApiException;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Lo que hace distinto reservar con DEUNA:
 *
 * <ul>
 *   <li><b>"De una"</b>: los espacios libres más próximos de todos los negocios cercanos de la
 *       categoría del tipo de servicio (un corte en barberías, una manicura en salones de uñas),
 *       listos para apartar en un toque.
 *   <li><b>Repetir mi última cita</b>: mismo negocio, servicio y profesional, en la fecha que
 *       toca según la frecuencia con que el cliente va.
 * </ul>
 */
@Service
public class QuickBookingService {

  private static final int NEARBY_BUSINESSES = 15;
  private static final int SLOTS_PER_BUSINESS = 2;
  private static final int MAX_RESULTS = 12;

  private final BusinessQueryService queries;
  private final BusinessRepository businesses;
  private final ServiceOfferingRepository services;
  private final AvailabilityService availability;
  private final BookingRepository bookings;
  private final DeunaProperties properties;
  private final Clock clock;

  public QuickBookingService(
      BusinessQueryService queries,
      BusinessRepository businesses,
      ServiceOfferingRepository services,
      AvailabilityService availability,
      BookingRepository bookings,
      DeunaProperties properties,
      Clock clock) {
    this.queries = queries;
    this.businesses = businesses;
    this.services = services;
    this.availability = availability;
    this.bookings = bookings;
    this.properties = properties;
    this.clock = clock;
  }

  public record QuickSlot(
      UUID businessId,
      String businessName,
      int accentHue,
      Double distanceKm,
      Double ratingAverage,
      int ratingCount,
      UUID serviceId,
      String serviceName,
      long priceCrc,
      int durationMinutes,
      Instant startsAt,
      List<UUID> staffIds) {}

  @Transactional(readOnly = true)
  public List<QuickSlot> soonest(double lat, double lng, ServiceKind kind, int radiusKm) {
    List<BusinessSummary> nearby =
        queries
            .search(
                new SearchCriteria(
                    lat,
                    lng,
                    radiusKm,
                    null,
                    kind.categorySlug(),
                    Sort.DISTANCE,
                    null,
                    null,
                    null))
            .stream()
            .limit(NEARBY_BUSINESSES)
            .toList();
    LocalDate today = LocalDate.now(clock.withZone(TimeConfig.COSTA_RICA));
    List<QuickSlot> results = new ArrayList<>();
    for (BusinessSummary b : nearby) {
      Optional<ServiceOffering> service = cheapestOfKind(b.id(), kind);
      if (service.isEmpty()) {
        continue;
      }
      for (LocalDate day : List.of(today, today.plusDays(1))) {
        List<Slot> slots = availability.forDay(b.id(), service.get().getId(), day, null).slots();
        if (slots.isEmpty()) {
          continue;
        }
        for (Slot slot : slots.subList(0, Math.min(SLOTS_PER_BUSINESS, slots.size()))) {
          results.add(
              new QuickSlot(
                  b.id(),
                  b.name(),
                  b.accentHue(),
                  b.distanceKm(),
                  b.ratingAverage(),
                  b.ratingCount(),
                  service.get().getId(),
                  service.get().getName(),
                  service.get().getPriceCrc(),
                  service.get().getDurationMinutes(),
                  slot.startsAt(),
                  slot.freeStaffIds()));
        }
        break;
      }
    }
    return results.stream()
        .sorted(
            Comparator.comparing(QuickSlot::startsAt)
                .thenComparing(s -> s.distanceKm() == null ? Double.MAX_VALUE : s.distanceKm()))
        .limit(MAX_RESULTS)
        .toList();
  }

  private Optional<ServiceOffering> cheapestOfKind(UUID businessId, ServiceKind kind) {
    return services.findByBusinessIdAndDeletedAtIsNullOrderByPositionAscNameAsc(businessId).stream()
        .filter(ServiceOffering::isBookable)
        .filter(s -> s.getKind() == kind)
        .min(Comparator.comparingLong(ServiceOffering::getPriceCrc));
  }

  // ---------- Repetir mi último corte ----------

  public record Rebook(
      UUID businessId,
      String businessName,
      int accentHue,
      UUID serviceId,
      String serviceName,
      long priceCrc,
      UUID staffId,
      String staffName,
      boolean sameStaff,
      int everyDays,
      LocalDate suggestedDate,
      Instant startsAt) {}

  @Transactional(readOnly = true)
  public Optional<Rebook> rebook(UUID customerId) {
    List<Booking> completed =
        bookings.findByCustomerIdAndStatusOrderByStartsAtDesc(customerId, BookingStatus.COMPLETED);
    for (Booking last : completed) {
      Optional<Rebook> suggestion = suggestFrom(last, completed);
      if (suggestion.isPresent()) {
        return suggestion;
      }
    }
    return Optional.empty();
  }

  private Optional<Rebook> suggestFrom(Booking last, List<Booking> history) {
    Business business = businesses.findById(last.getBusinessId()).filter(Business::isVisible).orElse(null);
    ServiceOffering service = services.findById(last.getServiceId()).filter(ServiceOffering::isBookable).orElse(null);
    if (business == null || service == null) {
      return Optional.empty();
    }
    int every = typicalInterval(history);
    LocalDate today = LocalDate.now(clock.withZone(TimeConfig.COSTA_RICA));
    LocalDate lastDay = LocalDate.ofInstant(last.getStartsAt(), TimeConfig.COSTA_RICA);
    LocalDate from = lastDay.plusDays(every);
    if (from.isBefore(today)) {
      from = today;
    }
    LocalDate limit = today.plusDays(properties.booking().maxDaysAhead());
    LocalDate until = from.plusDays(14).isBefore(limit) ? from.plusDays(14) : limit;
    // Primero con el mismo barbero (si sigue en el equipo); si no hay espacio, con cualquiera.
    if (isBookableStaff(business.getId(), last.getStaffId())) {
      for (LocalDate day = from; !day.isAfter(until); day = day.plusDays(1)) {
        List<Slot> slots =
            availability.forDay(business.getId(), service.getId(), day, last.getStaffId()).slots();
        if (!slots.isEmpty()) {
          return Optional.of(build(business, service, last, true, every, day, slots.getFirst()));
        }
      }
    }
    for (LocalDate day = from; !day.isAfter(until); day = day.plusDays(1)) {
      List<Slot> slots = availability.forDay(business.getId(), service.getId(), day, null).slots();
      if (!slots.isEmpty()) {
        return Optional.of(build(business, service, last, false, every, day, slots.getFirst()));
      }
    }
    return Optional.empty();
  }

  private boolean isBookableStaff(UUID businessId, UUID staffId) {
    try {
      availability.bookableStaff(businessId, staffId);
      return true;
    } catch (ApiException e) {
      return false;
    }
  }

  private static Rebook build(
      Business business,
      ServiceOffering service,
      Booking last,
      boolean sameStaff,
      int every,
      LocalDate day,
      Slot slot) {
    UUID staffId = sameStaff ? last.getStaffId() : null;
    return new Rebook(
        business.getId(),
        business.getName(),
        business.getAccentHue(),
        service.getId(),
        service.getName(),
        service.getPriceCrc(),
        staffId,
        sameStaff ? last.getStaffName() : null,
        sameStaff,
        every,
        day,
        slot.startsAt());
  }

  /** Cada cuántos días se corta (promedio entre citas), entre 7 y 60; 21 si hay poco historial. */
  static int typicalInterval(List<Booking> newestFirst) {
    if (newestFirst.size() < 2) {
      return 21;
    }
    long total = 0;
    int gaps = 0;
    for (int i = 0; i + 1 < newestFirst.size() && gaps < 5; i++) {
      total +=
          ChronoUnit.DAYS.between(
              newestFirst.get(i + 1).getStartsAt(), newestFirst.get(i).getStartsAt());
      gaps++;
    }
    long average = Math.round((double) total / gaps);
    return (int) Math.max(7, Math.min(60, average));
  }

}
