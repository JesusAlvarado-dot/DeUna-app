package cr.deuna.api.bookings;

import cr.deuna.api.businesses.Business;
import cr.deuna.api.businesses.BusinessRepository;
import cr.deuna.api.businesses.ServiceOffering;
import cr.deuna.api.businesses.StaffMember;
import cr.deuna.api.businesses.StaffRepository;
import cr.deuna.api.config.DeunaProperties;
import cr.deuna.api.config.TimeConfig;
import cr.deuna.api.scheduling.AvailabilityService;
import cr.deuna.api.scheduling.SlotCalculator.Slot;
import cr.deuna.api.shared.ApiException;
import cr.deuna.api.users.User;
import cr.deuna.api.users.UserRepository;
import org.springframework.http.HttpStatus;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Reservas del lado del cliente: congelar un espacio, confirmarlo, soltarlo y cancelarlo.
 *
 * <p>Anti-doble-reserva en tres capas: (1) el espacio debe salir del cálculo de disponibilidad,
 * (2) se bloquea la fila del barbero y se vuelve a verificar, (3) la restricción de exclusión
 * de PostgreSQL rechaza cualquier cruce que se haya escapado (→ 409 SLOT_TAKEN).
 */
@Service
public class BookingService {

  private static final Logger log = LoggerFactory.getLogger(BookingService.class);

  private final BookingRepository bookings;
  private final BusinessRepository businesses;
  private final StaffRepository staff;
  private final AvailabilityService availability;
  private final DeunaProperties.Booking config;
  private final UserRepository users;
  private final BookingNotifier notifier;
  private final Clock clock;

  public BookingService(
      BookingRepository bookings,
      BusinessRepository businesses,
      StaffRepository staff,
      AvailabilityService availability,
      UserRepository users,
      BookingNotifier notifier,
      DeunaProperties properties,
      Clock clock) {
    this.bookings = bookings;
    this.businesses = businesses;
    this.staff = staff;
    this.availability = availability;
    this.users = users;
    this.notifier = notifier;
    this.config = properties.booking();
    this.clock = clock;
  }

  public record HoldRequest(UUID businessId, UUID serviceId, UUID staffId, Instant startsAt) {}

  /**
   * Congela un espacio por {@code deuna.booking.hold-minutes}. Si el cliente ya tenía otra
   * retención viva, se suelta (una retención por cliente a la vez).
   */
  @Transactional
  public Booking hold(UUID customerId, HoldRequest request) {
    Instant now = clock.instant();
    if (config.requireVerifiedEmail()
        && !users.findById(customerId).map(User::isEmailVerified).orElse(false)) {
      throw new ApiException(
          HttpStatus.FORBIDDEN,
          "EMAIL_NOT_VERIFIED",
          "Confirmá tu correo para poder reservar. Te enviamos un enlace al registrarte.");
    }
    // Primero se suelta la retención anterior del cliente: si vuelve atrás y elige el mismo
    // horario, su propia retención no debe bloquearlo. Si algo falla, el rollback la restaura.
    releaseActiveHolds(customerId, now);

    LocalDate date = LocalDate.ofInstant(request.startsAt(), TimeConfig.COSTA_RICA);
    var day =
        availability.forDay(request.businessId(), request.serviceId(), date, request.staffId());
    Slot slot =
        day.slots().stream()
            .filter(s -> s.startsAt().equals(request.startsAt()))
            .findFirst()
            .orElseThrow(
                () ->
                    ApiException.conflict(
                        "SLOT_UNAVAILABLE", "Ese horario ya no está disponible. Elegí otro."));

    ServiceOffering service = day.service();
    for (UUID staffId : slot.freeStaffIds()) {
      StaffMember member = staff.lockById(staffId).orElseThrow();
      bookings.expireHoldsForStaff(now, staffId);
      boolean taken =
          !bookings
              .findOccupying(
                  List.of(staffId), slot.startsAt(), slot.endsAt(), BookingStatus.OCCUPYING, now)
              .isEmpty();
      if (taken) {
        continue;
      }
      Booking booking =
          Booking.hold(
              request.businessId(),
              staffId,
              service.getId(),
              customerId,
              service.getName(),
              member.getDisplayName(),
              service.getPriceCrc(),
              service.getDurationMinutes(),
              slot.startsAt(),
              Duration.ofMinutes(config.holdMinutes()),
              now);
      Booking saved = bookings.saveAndFlush(booking);
      log.info(
          "Retención {} creada: barbero {} a las {} hasta {}",
          saved.getId(),
          staffId,
          saved.getStartsAt(),
          saved.getHoldExpiresAt());
      return saved;
    }
    throw ApiException.conflict("SLOT_TAKEN", "Ese espacio acaba de ser tomado. Elegí otro horario.");
  }

  @Transactional
  public Booking confirm(UUID customerId, UUID bookingId, String notes) {
    Booking booking = requireOwnBooking(customerId, bookingId);
    booking.confirm(notes, clock.instant());
    notifier.requested(booking);
    return booking;
  }

  /** "Sí voy": desde el recordatorio. Le da tranquilidad al barbero. */
  @Transactional
  public Booking confirmAttendance(UUID customerId, UUID bookingId) {
    Booking booking = requireOwnBooking(customerId, bookingId);
    booking.confirmAttendance(clock.instant());
    notifier.attendanceConfirmed(booking);
    return booking;
  }

  @Transactional
  public Booking release(UUID customerId, UUID bookingId) {
    Booking booking = requireOwnBooking(customerId, bookingId);
    booking.release(clock.instant());
    return booking;
  }

  @Transactional
  public Booking cancel(UUID customerId, UUID bookingId) {
    Booking booking = requireOwnBooking(customerId, bookingId);
    booking.cancel(clock.instant());
    notifier.cancelledByCustomer(booking);
    return booking;
  }

  @Transactional(readOnly = true)
  public List<Booking> myBookings(UUID customerId) {
    return bookings.findByCustomerIdAndStatusNotOrderByStartsAtDesc(
        customerId, BookingStatus.EXPIRED);
  }

  @Transactional(readOnly = true)
  public Booking myBooking(UUID customerId, UUID bookingId) {
    return requireOwnBooking(customerId, bookingId);
  }

  /** Proceso periódico: libera los espacios cuyas retenciones vencieron. */
  @Transactional
  public int expireStaleHolds() {
    return bookings.expireAllHolds(clock.instant());
  }

  public Business businessOf(Booking booking) {
    return businesses.findById(booking.getBusinessId()).orElseThrow();
  }

  private void releaseActiveHolds(UUID customerId, Instant now) {
    for (Booking previous : bookings.findByCustomerIdAndStatus(customerId, BookingStatus.HELD)) {
      if (previous.isHoldActive(now)) {
        previous.release(now);
      } else {
        previous.expire(now);
      }
    }
    bookings.flush();
  }

  private Booking requireOwnBooking(UUID customerId, UUID bookingId) {
    Booking booking =
        bookings.findById(bookingId).orElseThrow(() -> ApiException.notFound("La reserva"));
    if (!booking.getCustomerId().equals(customerId)) {
      log.warn("Acceso denegado: usuario {} intentó usar la reserva {}", customerId, bookingId);
      throw ApiException.forbidden();
    }
    return booking;
  }
}
