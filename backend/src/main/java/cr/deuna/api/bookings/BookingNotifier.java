package cr.deuna.api.bookings;

import cr.deuna.api.businesses.Business;
import cr.deuna.api.businesses.BusinessRepository;
import cr.deuna.api.config.TimeConfig;
import cr.deuna.api.notifications.NotificationService;
import cr.deuna.api.notifications.NotificationService.Channel;
import java.time.format.DateTimeFormatter;
import java.util.Locale;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Component;

/** Avisos de cada cambio de una reserva, al cliente o al negocio según corresponda. */
@Component
public class BookingNotifier {

  private static final DateTimeFormatter WHEN =
      DateTimeFormatter.ofPattern("EEEE d 'de' MMMM, h:mm a", Locale.forLanguageTag("es-CR"));

  private final NotificationService notifications;
  private final BusinessRepository businesses;
  private final ApplicationEventPublisher events;

  public BookingNotifier(
      NotificationService notifications,
      BusinessRepository businesses,
      ApplicationEventPublisher events) {
    this.notifications = notifications;
    this.businesses = businesses;
    this.events = events;
  }

  public static String when(Booking b) {
    return WHEN.format(b.getStartsAt().atZone(TimeConfig.COSTA_RICA));
  }

  private Business business(Booking b) {
    return businesses.findById(b.getBusinessId()).orElseThrow();
  }

  /** El cliente confirmó: el negocio tiene una solicitud nueva. */
  public void requested(Booking b) {
    notifications.notify(
        business(b).getOwnerId(),
        "BOOKING_REQUESTED",
        "Nueva solicitud: " + b.getServiceName(),
        "Para el " + when(b) + " con " + b.getStaffName() + ". Aceptala o rechazala en tu agenda.",
        "/panel",
        Channel.IN_APP_AND_EMAIL);
  }

  public void accepted(Booking b) {
    notifications.notify(
        b.getCustomerId(),
        "BOOKING_CONFIRMED",
        "¡Cita confirmada en " + business(b).getName() + "!",
        b.getServiceName() + " con " + b.getStaffName() + " el " + when(b) + ".",
        "/reserva/" + b.getId(),
        Channel.IN_APP_AND_EMAIL);
  }

  public void rejected(Booking b) {
    notifications.notify(
        b.getCustomerId(),
        "BOOKING_REJECTED",
        business(b).getName() + " no pudo aceptar tu cita",
        "El espacio del " + when(b) + " ya no está disponible. Buscá otro horario en DEUNA.",
        "/barberia/" + b.getBusinessId(),
        Channel.IN_APP_AND_EMAIL);
    events.publishEvent(new SlotFreedEvent(b.getId()));
  }

  public void cancelledByBusiness(Booking b) {
    notifications.notify(
        b.getCustomerId(),
        "BOOKING_CANCELLED",
        business(b).getName() + " canceló tu cita",
        "Tu cita del " + when(b) + " fue cancelada por la barbería. Disculpá la molestia.",
        "/barberia/" + b.getBusinessId(),
        Channel.IN_APP_AND_EMAIL);
    events.publishEvent(new SlotFreedEvent(b.getId()));
  }

  public void cancelledByCustomer(Booking b) {
    notifications.notify(
        business(b).getOwnerId(),
        "BOOKING_CANCELLED",
        "Cita cancelada: " + b.getServiceName(),
        "El cliente canceló la cita del " + when(b) + " con " + b.getStaffName() + ".",
        "/panel/agenda",
        Channel.IN_APP_AND_EMAIL);
    events.publishEvent(new SlotFreedEvent(b.getId()));
  }

  public void attendanceConfirmed(Booking b) {
    notifications.notify(
        business(b).getOwnerId(),
        "ATTENDANCE_CONFIRMED",
        "Asistencia confirmada",
        "El cliente confirmó que llega a su cita del " + when(b) + ".",
        "/panel/agenda",
        Channel.IN_APP);
  }

  public void reminder(Booking b, boolean soon) {
    String businessName = business(b).getName();
    notifications.notify(
        b.getCustomerId(),
        soon ? "REMINDER_SOON" : "REMINDER_DAY",
        soon ? "Tu cita es pronto" : "Recordatorio de tu cita",
        b.getServiceName()
            + " en "
            + businessName
            + " el "
            + when(b)
            + ". Confirmá que vas o cancelá para liberar el espacio.",
        "/reserva/" + b.getId(),
        Channel.IN_APP_AND_EMAIL);
  }
}
