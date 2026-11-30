package cr.deuna.api.experience;

import cr.deuna.api.bookings.Booking;
import cr.deuna.api.bookings.BookingNotifier;
import cr.deuna.api.bookings.BookingRepository;
import cr.deuna.api.bookings.SlotFreedEvent;
import cr.deuna.api.businesses.Business;
import cr.deuna.api.businesses.BusinessRepository;
import cr.deuna.api.config.DeunaProperties;
import cr.deuna.api.config.TimeConfig;
import cr.deuna.api.notifications.NotificationService;
import cr.deuna.api.notifications.NotificationService.Channel;
import cr.deuna.api.scheduling.AvailabilityService;
import cr.deuna.api.shared.ApiException;
import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.event.TransactionalEventListener;

/**
 * Lista de espera: cuando un día está lleno, el cliente se anota y se le avisa apenas alguien
 * cancela o el negocio rechaza una cita en su franja. El aviso va a todos los anotados que
 * calcen: el primero que aparte, se lo queda (la retención de 10 min hace el resto).
 */
@Service
public class WaitlistService {

  private static final Logger log = LoggerFactory.getLogger(WaitlistService.class);

  private final JdbcClient jdbc;
  private final BusinessRepository businesses;
  private final BookingRepository bookings;
  private final AvailabilityService availability;
  private final NotificationService notifications;
  private final DeunaProperties properties;
  private final Clock clock;

  public WaitlistService(
      JdbcClient jdbc,
      BusinessRepository businesses,
      BookingRepository bookings,
      AvailabilityService availability,
      NotificationService notifications,
      DeunaProperties properties,
      Clock clock) {
    this.jdbc = jdbc;
    this.businesses = businesses;
    this.bookings = bookings;
    this.availability = availability;
    this.notifications = notifications;
    this.properties = properties;
    this.clock = clock;
  }

  public record JoinRequest(
      UUID businessId, UUID serviceId, UUID staffId, LocalDate day, Integer fromMinute, Integer toMinute) {}

  public record Entry(
      UUID id,
      UUID businessId,
      String businessName,
      UUID serviceId,
      String serviceName,
      String staffName,
      LocalDate day,
      int fromMinute,
      int toMinute,
      String status) {}

  @Transactional
  public Entry join(UUID customerId, JoinRequest request) {
    Business business =
        businesses
            .findById(request.businessId())
            .filter(Business::isVisible)
            .orElseThrow(() -> ApiException.notFound("El establecimiento"));
    availability.requireBookableService(business.getId(), request.serviceId());
    if (request.staffId() != null) {
      availability.bookableStaff(business.getId(), request.staffId());
    }
    LocalDate today = LocalDate.now(clock.withZone(TimeConfig.COSTA_RICA));
    if (request.day().isBefore(today)
        || request.day().isAfter(today.plusDays(properties.booking().maxDaysAhead()))) {
      throw ApiException.badRequest("BAD_DATE", "Elegí un día entre hoy y los próximos 30 días.");
    }
    int from = request.fromMinute() == null ? 0 : request.fromMinute();
    int to = request.toMinute() == null ? 1440 : request.toMinute();
    if (from < 0 || to > 1440 || to <= from) {
      throw ApiException.badRequest("BAD_WINDOW", "La franja horaria no es válida.");
    }
    long active =
        jdbc.sql("SELECT count(*) FROM waitlist_entries WHERE customer_id = :c AND status = 'ACTIVE'")
            .param("c", customerId)
            .query(Long.class)
            .single();
    if (active >= properties.booking().maxActiveWaitlist()) {
      throw ApiException.conflict(
          "WAITLIST_LIMIT",
          "Podés estar en " + properties.booking().maxActiveWaitlist() + " listas de espera a la vez.");
    }
    UUID id = UUID.randomUUID();
    jdbc.sql(
            """
            INSERT INTO waitlist_entries (id, customer_id, business_id, service_id, staff_id, day,
                                          from_minute, to_minute, status, created_at)
            VALUES (:id, :c, :b, :s, :st, :day, :from, :to, 'ACTIVE', :now)
            """)
        .param("id", id)
        .param("c", customerId)
        .param("b", business.getId())
        .param("s", request.serviceId())
        .param("st", request.staffId())
        .param("day", request.day())
        .param("from", from)
        .param("to", to)
        .param("now", OffsetDateTime.ofInstant(clock.instant(), ZoneOffset.UTC))
        .update();
    return mine(customerId).stream().filter(e -> e.id().equals(id)).findFirst().orElseThrow();
  }

  @Transactional(readOnly = true)
  public List<Entry> mine(UUID customerId) {
    return jdbc.sql(
            """
            SELECT w.id, w.business_id, b.name AS business, w.service_id, s.name AS service,
                   st.display_name AS staff, w.day, w.from_minute, w.to_minute, w.status
            FROM waitlist_entries w
            JOIN businesses b ON b.id = w.business_id
            JOIN services s ON s.id = w.service_id
            LEFT JOIN staff st ON st.id = w.staff_id
            WHERE w.customer_id = :c AND w.status IN ('ACTIVE', 'NOTIFIED')
            ORDER BY w.day, w.from_minute
            """)
        .param("c", customerId)
        .query(
            (rs, i) ->
                new Entry(
                    rs.getObject("id", UUID.class),
                    rs.getObject("business_id", UUID.class),
                    rs.getString("business"),
                    rs.getObject("service_id", UUID.class),
                    rs.getString("service"),
                    rs.getString("staff"),
                    rs.getObject("day", LocalDate.class),
                    rs.getInt("from_minute"),
                    rs.getInt("to_minute"),
                    rs.getString("status")))
        .list();
  }

  @Transactional
  public void leave(UUID customerId, UUID entryId) {
    int updated =
        jdbc.sql(
                "UPDATE waitlist_entries SET status = 'CANCELLED' WHERE id = :id AND customer_id = :c"
                    + " AND status IN ('ACTIVE', 'NOTIFIED')")
            .param("id", entryId)
            .param("c", customerId)
            .update();
    if (updated == 0) {
      throw ApiException.notFound("La entrada de la lista de espera");
    }
  }

  /** Se liberó un espacio: avisar a quienes esperan ese día y franja (y barbero, si eligieron). */
  @Async
  @TransactionalEventListener
  @Transactional(propagation = Propagation.REQUIRES_NEW)
  public void onSlotFreed(SlotFreedEvent event) {
    Booking freed = bookings.findById(event.bookingId()).orElse(null);
    if (freed == null) {
      return;
    }
    LocalDateTime local = LocalDateTime.ofInstant(freed.getStartsAt(), TimeConfig.COSTA_RICA);
    int minute = local.getHour() * 60 + local.getMinute();
    if (freed.getStartsAt().isBefore(clock.instant())) {
      return;
    }
    Business business = businesses.findById(freed.getBusinessId()).orElseThrow();
    var waiting =
        jdbc.sql(
                """
                SELECT id, customer_id, service_id FROM waitlist_entries
                WHERE business_id = :b AND day = :day AND status = 'ACTIVE'
                  AND (staff_id IS NULL OR staff_id = :staff)
                  AND from_minute <= :minute AND to_minute > :minute
                FOR UPDATE SKIP LOCKED
                """)
            .param("b", freed.getBusinessId())
            .param("day", local.toLocalDate())
            .param("staff", freed.getStaffId())
            .param("minute", minute)
            .query(
                (rs, i) ->
                    new UUID[] {
                      rs.getObject("id", UUID.class),
                      rs.getObject("customer_id", UUID.class),
                      rs.getObject("service_id", UUID.class)
                    })
            .list();
    for (UUID[] row : waiting) {
      notifications.notify(
          row[1],
          "WAITLIST_SLOT",
          "¡Se liberó un espacio en " + business.getName() + "!",
          "Hay un espacio el "
              + BookingNotifier.when(freed)
              + " con "
              + freed.getStaffName()
              + ". Aparta rápido: el primero que confirme se lo queda.",
          "/barberia/" + business.getId() + "/reservar?servicio=" + row[2],
          Channel.IN_APP_AND_EMAIL);
      jdbc.sql("UPDATE waitlist_entries SET status = 'NOTIFIED', notified_at = :now WHERE id = :id")
          .param("id", row[0])
          .param("now", OffsetDateTime.ofInstant(clock.instant(), ZoneOffset.UTC))
          .update();
    }
    if (!waiting.isEmpty()) {
      log.info("Espacio liberado de la cita {}: {} avisos de lista de espera", freed.getId(), waiting.size());
    }
  }
}
