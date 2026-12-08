package cr.deuna.api.experience;

import static org.assertj.core.api.Assertions.assertThat;

import cr.deuna.api.bookings.Booking;
import cr.deuna.api.bookings.BookingRepository;
import cr.deuna.api.bookings.BookingService;
import cr.deuna.api.bookings.BookingStatus;
import cr.deuna.api.bookings.ReminderJob;
import cr.deuna.api.businesses.ServiceKind;
import cr.deuna.api.config.TimeConfig;
import cr.deuna.api.notifications.NotificationService;
import cr.deuna.api.owner.OwnerService;
import cr.deuna.api.owner.OwnerService.BookingAction;
import cr.deuna.api.support.Fixtures;
import cr.deuna.api.support.Fixtures.Shop;
import cr.deuna.api.support.IntegrationTest;
import cr.deuna.api.support.MutableClock;
import cr.deuna.api.support.TestClockConfig;
import cr.deuna.api.users.Role;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;
import java.util.function.Predicate;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/** "De una", repetir corte, lista de espera, avisos y recordatorios. */
@IntegrationTest
class ExperienceIntegrationTest {

  private static final LocalDate MONDAY = LocalDate.of(2030, 1, 7);

  @Autowired MutableClock clock;
  @Autowired Fixtures fixtures;
  @Autowired BookingService bookingService;
  @Autowired BookingRepository bookings;
  @Autowired OwnerService owner;
  @Autowired QuickBookingService quick;
  @Autowired WaitlistService waitlist;
  @Autowired NotificationService notifications;
  @Autowired ReminderJob reminders;

  @BeforeEach
  void resetClock() {
    clock.set(TestClockConfig.MONDAY_8AM);
  }

  private static Instant at(LocalDate day, int hour, int minute) {
    return ZonedDateTime.of(day.atTime(hour, minute), TimeConfig.COSTA_RICA).toInstant();
  }

  private Booking book(Shop shop, UUID customer, UUID staffId, Instant start) {
    Booking hold =
        bookingService.hold(
            customer,
            new BookingService.HoldRequest(
                shop.business().getId(), shop.haircut().getId(), staffId, start));
    return bookingService.confirm(customer, hold.getId(), null);
  }

  /** Los avisos de lista de espera llegan en segundo plano: esperamos hasta 5 s. */
  private List<NotificationService.Item> awaitNotifications(
      UUID userId, Predicate<NotificationService.Item> match) throws InterruptedException {
    long deadline = System.currentTimeMillis() + 5000;
    List<NotificationService.Item> found = List.of();
    while (System.currentTimeMillis() < deadline) {
      found = notifications.latest(userId).stream().filter(match).toList();
      if (!found.isEmpty()) {
        return found;
      }
      Thread.sleep(25);
    }
    return found;
  }

  @Test
  void deUnaMuestraElPrimerEspacioLibreCercaPorTipoDeServicio() {
    // Lejos del resto de barberías de prueba (Guanacaste) para aislar el resultado.
    Shop near = fixtures.shop("De una cerca", 10.6300, -85.4400);
    Shop far = fixtures.shop("De una lejos", 10.6600, -85.4400);
    UUID customer = fixtures.user(Role.CUSTOMER).getId();
    // En la cercana, los dos barberos están ocupados a las 9:00.
    book(near, customer, near.staff().get(0).getId(), at(MONDAY, 9, 0));
    book(near, fixtures.user(Role.CUSTOMER).getId(), near.staff().get(1).getId(), at(MONDAY, 9, 0));

    var slots = quick.soonest(10.6300, -85.4400, ServiceKind.CORTE, 10);

    assertThat(slots).isNotEmpty();
    assertThat(slots.getFirst().startsAt()).isEqualTo(at(MONDAY, 9, 0));
    assertThat(slots.getFirst().businessId()).isEqualTo(far.business().getId());
    assertThat(slots)
        .filteredOn(s -> s.businessId().equals(near.business().getId()))
        .first()
        .extracting(QuickBookingService.QuickSlot::startsAt)
        .isEqualTo(at(MONDAY, 9, 30));
    assertThat(quick.soonest(10.6300, -85.4400, ServiceKind.BARBA, 10)).isEmpty();
  }

  @Test
  void repetirCorteSugiereMismoBarberoSegunSuFrecuencia() {
    Shop shop = fixtures.shop("Repetir", 9.93, -84.07);
    UUID customer = fixtures.user(Role.CUSTOMER).getId();
    UUID barber = shop.staff().get(1).getId();
    for (LocalDate day : List.of(MONDAY.minusDays(14), MONDAY.minusDays(7))) {
      bookings.save(
          Booking.withStatus(
              shop.business().getId(),
              barber,
              shop.haircut().getId(),
              customer,
              "Corte clásico",
              "Barbero Dos",
              4000,
              30,
              at(day, 10, 0),
              BookingStatus.COMPLETED,
              TestClockConfig.MONDAY_8AM));
    }

    var suggestion = quick.rebook(customer).orElseThrow();

    assertThat(suggestion.everyDays()).isEqualTo(7);
    assertThat(suggestion.sameStaff()).isTrue();
    assertThat(suggestion.staffId()).isEqualTo(barber);
    assertThat(suggestion.suggestedDate()).isEqualTo(MONDAY);
    assertThat(suggestion.startsAt()).isEqualTo(at(MONDAY, 9, 0));
    assertThat(quick.rebook(fixtures.user(Role.CUSTOMER).getId())).isEmpty();
  }

  @Test
  void avisosAlDuenoYAlClienteEnCadaPaso() {
    Shop shop = fixtures.shop("Avisos", 9.93, -84.07);
    UUID customer = fixtures.user(Role.CUSTOMER).getId();

    Booking booking = book(shop, customer, null, at(MONDAY, 10, 0));
    assertThat(notifications.latest(shop.owner().getId()))
        .extracting(NotificationService.Item::type)
        .contains("BOOKING_REQUESTED");

    owner.act(shop.owner().getId(), booking.getId(), BookingAction.ACCEPT);
    assertThat(notifications.latest(customer))
        .extracting(NotificationService.Item::type)
        .contains("BOOKING_CONFIRMED");
    assertThat(notifications.unread(customer)).isEqualTo(1);

    bookingService.confirmAttendance(customer, booking.getId());
    assertThat(bookings.findById(booking.getId()).orElseThrow().getAttendanceConfirmedAt()).isNotNull();
    assertThat(notifications.latest(shop.owner().getId()))
        .extracting(NotificationService.Item::type)
        .contains("ATTENDANCE_CONFIRMED");

    notifications.markAllRead(customer);
    assertThat(notifications.unread(customer)).isZero();
  }

  @Test
  void laListaDeEsperaAvisaCuandoSeLiberaUnEspacioEnLaFranja() throws Exception {
    Shop shop = fixtures.shop("Lista de espera", 9.93, -84.07);
    UUID first = fixtures.user(Role.CUSTOMER).getId();
    UUID second = fixtures.user(Role.CUSTOMER).getId();
    Booking a = book(shop, first, shop.staff().get(0).getId(), at(MONDAY, 11, 0));
    book(shop, second, shop.staff().get(1).getId(), at(MONDAY, 11, 0));

    UUID waiting = fixtures.user(Role.CUSTOMER).getId();
    UUID other = fixtures.user(Role.CUSTOMER).getId();
    waitlist.join(
        waiting,
        new WaitlistService.JoinRequest(
            shop.business().getId(), shop.haircut().getId(), null, MONDAY, 10 * 60 + 30, 12 * 60));
    // Otra persona espera, pero en una franja que no incluye las 11:00.
    waitlist.join(
        other,
        new WaitlistService.JoinRequest(
            shop.business().getId(), shop.haircut().getId(), null, MONDAY, 9 * 60, 10 * 60));

    bookingService.cancel(first, a.getId());

    var notified = awaitNotifications(waiting, n -> n.type().equals("WAITLIST_SLOT"));
    assertThat(notified).hasSize(1);
    assertThat(notified.getFirst().link()).contains("/barberia/" + shop.business().getId());
    assertThat(waitlist.mine(waiting)).extracting(WaitlistService.Entry::status).containsExactly("NOTIFIED");
    assertThat(notifications.latest(other)).noneMatch(n -> n.type().equals("WAITLIST_SLOT"));
  }

  @Test
  void recordatoriosElDiaAntesYDosHorasAntesUnaSolaVez() {
    Shop shop = fixtures.shop("Recordatorios", 9.93, -84.07);
    UUID customer = fixtures.user(Role.CUSTOMER).getId();
    LocalDate nextMonday = MONDAY.plusDays(7);
    Booking booking = book(shop, customer, null, at(nextMonday, 9, 0));
    owner.act(shop.owner().getId(), booking.getId(), BookingAction.ACCEPT);

    clock.set(at(nextMonday.minusDays(1), 12, 0)); // 21 h antes
    reminders.sendDue();
    reminders.sendDue();
    clock.set(at(nextMonday, 7, 30)); // 1 h 30 antes
    reminders.sendDue();

    var types = notifications.latest(customer).stream().map(NotificationService.Item::type).toList();
    assertThat(types).filteredOn("REMINDER_DAY"::equals).hasSize(1);
    assertThat(types).filteredOn("REMINDER_SOON"::equals).hasSize(1);
  }

  @Test
  void deUnaBuscaSoloEnLaCategoriaDelTipoDeServicio() {
    // Un salón de uñas y una barbería en el mismo lugar (Limón, lejos del resto de pruebas).
    Shop salon = fixtures.nailSalon("Uñas De una", 9.9900, -83.0300);
    Shop barber = fixtures.shop("Barbería junto al salón", 9.9901, -83.0300);

    var manis = quick.soonest(9.9900, -83.0300, ServiceKind.MANICURA, 5);
    assertThat(manis).isNotEmpty();
    assertThat(manis).allMatch(s -> s.businessId().equals(salon.business().getId()));
    assertThat(manis.getFirst().durationMinutes()).isEqualTo(60);

    var cuts = quick.soonest(9.9900, -83.0300, ServiceKind.CORTE, 5);
    assertThat(cuts).isNotEmpty();
    assertThat(cuts).anyMatch(s -> s.businessId().equals(barber.business().getId()));
    assertThat(cuts).noneMatch(s -> s.businessId().equals(salon.business().getId()));
  }

  @Test
  void unSalonDeUnasNoPuedeUsarTiposDeBarberia() {
    Shop salon = fixtures.nailSalon("Uñas Tipos", 9.80, -83.10);
    UUID ownerId = salon.owner().getId();

    var pedicura =
        owner.createService(
            ownerId,
            new OwnerService.ServiceInput("Pedicura", null, 60, 9000, true, ServiceKind.PEDICURA));
    assertThat(pedicura.getKind()).isEqualTo(ServiceKind.PEDICURA);
    owner.createService(
        ownerId, new OwnerService.ServiceInput("Retiro", null, 30, 3000, true, ServiceKind.OTRO));

    try {
      owner.createService(
          ownerId, new OwnerService.ServiceInput("Fade", null, 30, 4000, true, ServiceKind.FADE));
      org.junit.jupiter.api.Assertions.fail("Debía rechazar el tipo FADE en un salón de uñas");
    } catch (cr.deuna.api.shared.ApiException e) {
      assertThat(e.code()).isEqualTo("KIND_NOT_IN_CATEGORY");
    }
  }
}
