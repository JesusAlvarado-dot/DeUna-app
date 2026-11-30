package cr.deuna.api.bookings;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import cr.deuna.api.businesses.BusinessQueryService;
import cr.deuna.api.businesses.BusinessQueryService.SearchCriteria;
import cr.deuna.api.businesses.BusinessRepository;
import cr.deuna.api.config.TimeConfig;
import cr.deuna.api.owner.OwnerService;
import cr.deuna.api.owner.OwnerService.BookingAction;
import cr.deuna.api.reviews.ReviewService;
import cr.deuna.api.scheduling.AvailabilityService;
import cr.deuna.api.scheduling.SlotCalculator.Slot;
import cr.deuna.api.shared.ApiException;
import cr.deuna.api.support.Fixtures;
import cr.deuna.api.support.Fixtures.Shop;
import cr.deuna.api.support.IntegrationTest;
import cr.deuna.api.support.MutableClock;
import cr.deuna.api.support.TestClockConfig;
import cr.deuna.api.users.Role;
import cr.deuna.api.users.User;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZonedDateTime;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.dao.DataIntegrityViolationException;

@IntegrationTest
class BookingFlowIntegrationTest {

  private static final LocalDate MONDAY = LocalDate.of(2030, 1, 7);

  @Autowired MutableClock clock;
  @Autowired Fixtures fixtures;
  @Autowired AvailabilityService availability;
  @Autowired BookingService bookings;
  @Autowired BookingRepository bookingRepository;
  @Autowired OwnerService owner;
  @Autowired ReviewService reviews;
  @Autowired BusinessRepository businesses;
  @Autowired BusinessQueryService queries;

  @BeforeEach
  void resetClock() {
    clock.set(TestClockConfig.MONDAY_8AM);
  }

  private static Instant at(int hour, int minute) {
    return ZonedDateTime.of(MONDAY.atTime(hour, minute), TimeConfig.COSTA_RICA).toInstant();
  }

  private static String code(Runnable action) {
    try {
      action.run();
      return null;
    } catch (ApiException e) {
      return e.code();
    }
  }

  private BookingService.HoldRequest request(Shop shop, UUID staffId, Instant start) {
    return new BookingService.HoldRequest(
        shop.business().getId(), shop.haircut().getId(), staffId, start);
  }

  @Test
  void laDisponibilidadRespetaElHorarioDelNegocio() {
    Shop shop = fixtures.shop("Disponibilidad", 9.93, -84.07);

    var day = availability.forDay(shop.business().getId(), shop.haircut().getId(), MONDAY, null);

    assertThat(day.open()).isTrue();
    assertThat(day.slots()).hasSize(6); // 9:00 a 11:30, cada 30 min
    assertThat(day.slots().getFirst().startsAt()).isEqualTo(at(9, 0));
    assertThat(day.slots().getFirst().freeStaffIds()).hasSize(2);

    var tuesday =
        availability.forDay(
            shop.business().getId(), shop.haircut().getId(), MONDAY.plusDays(1), null);
    assertThat(tuesday.open()).isFalse();
    assertThat(tuesday.slots()).isEmpty();
  }

  @Test
  void laRetencionCongelaElEspacioDiezMinutosYLuegoLoLibera() {
    Shop shop = fixtures.shop("Retención", 9.93, -84.07);
    UUID barber = shop.staff().getFirst().getId();
    User andrea = fixtures.user(Role.CUSTOMER);
    User bruno = fixtures.user(Role.CUSTOMER);

    Booking hold = bookings.hold(andrea.getId(), request(shop, barber, at(9, 0)));
    assertThat(hold.getStatus()).isEqualTo(BookingStatus.HELD);
    assertThat(hold.getHoldExpiresAt()).isEqualTo(clock.instant().plus(Duration.ofMinutes(10)));

    // Mientras dura la retención nadie más ve ni puede tomar ese espacio con ese barbero.
    var forBarber =
        availability.forDay(shop.business().getId(), shop.haircut().getId(), MONDAY, barber);
    assertThat(forBarber.slots()).extracting(Slot::startsAt).doesNotContain(at(9, 0));
    assertThat(code(() -> bookings.hold(bruno.getId(), request(shop, barber, at(9, 0)))))
        .isEqualTo("SLOT_UNAVAILABLE");

    // A los 10 minutos se libera solo.
    clock.advance(Duration.ofMinutes(10).plusSeconds(1));
    var afterExpiry =
        availability.forDay(shop.business().getId(), shop.haircut().getId(), MONDAY, barber);
    assertThat(afterExpiry.slots()).extracting(Slot::startsAt).contains(at(9, 0));

    Booking brunoHold = bookings.hold(bruno.getId(), request(shop, barber, at(9, 0)));
    assertThat(brunoHold.getStaffId()).isEqualTo(barber);
    assertThat(code(() -> bookings.confirm(andrea.getId(), hold.getId(), null)))
        .isEqualTo("INVALID_STATUS");
  }

  @Test
  void sinPreferenciaSeAsignaElBarberoLibreYLuegoNoQuedanEspacios() {
    Shop shop = fixtures.shop("Sin preferencia", 9.93, -84.07);
    UUID first = shop.staff().get(0).getId();
    UUID second = shop.staff().get(1).getId();

    Booking a = bookings.hold(fixtures.user(Role.CUSTOMER).getId(), request(shop, first, at(10, 0)));
    Booking b = bookings.hold(fixtures.user(Role.CUSTOMER).getId(), request(shop, null, at(10, 0)));

    assertThat(a.getStaffId()).isEqualTo(first);
    assertThat(b.getStaffId()).isEqualTo(second);
    assertThat(
            code(
                () -> bookings.hold(fixtures.user(Role.CUSTOMER).getId(), request(shop, null, at(10, 0)))))
        .isEqualTo("SLOT_UNAVAILABLE");
  }

  @Test
  void unaNuevaRetencionSueltaLaAnteriorDelMismoCliente() {
    Shop shop = fixtures.shop("Una retención", 9.93, -84.07);
    UUID barber = shop.staff().getFirst().getId();
    UUID customer = fixtures.user(Role.CUSTOMER).getId();

    Booking first = bookings.hold(customer, request(shop, barber, at(9, 0)));
    // Vuelve atrás y elige el mismo horario: su propia retención no lo bloquea.
    Booking again = bookings.hold(customer, request(shop, barber, at(9, 0)));
    Booking other = bookings.hold(customer, request(shop, barber, at(11, 0)));

    assertThat(bookingRepository.findById(first.getId()).orElseThrow().getStatus())
        .isEqualTo(BookingStatus.EXPIRED);
    assertThat(bookingRepository.findById(again.getId()).orElseThrow().getStatus())
        .isEqualTo(BookingStatus.EXPIRED);
    assertThat(bookingRepository.findByCustomerIdAndStatus(customer, BookingStatus.HELD))
        .extracting(Booking::getId)
        .containsExactly(other.getId());
  }

  @Test
  void confirmarDespuesDeLosDiezMinutosFalla() {
    Shop shop = fixtures.shop("Vencida", 9.93, -84.07);
    UUID customer = fixtures.user(Role.CUSTOMER).getId();
    Booking hold = bookings.hold(customer, request(shop, null, at(9, 30)));

    clock.advance(Duration.ofMinutes(11));

    assertThat(code(() -> bookings.confirm(customer, hold.getId(), null))).isEqualTo("HOLD_EXPIRED");
  }

  @Test
  void cicloCompletoConResenaVerificada() {
    Shop shop = fixtures.shop("Ciclo completo", 9.93, -84.07);
    UUID customer = fixtures.user(Role.CUSTOMER).getId();
    UUID ownerId = shop.owner().getId();

    Booking hold = bookings.hold(customer, request(shop, null, at(9, 0)));
    assertThat(code(() -> reviews.create(customer, hold.getId(), 5, "¡Tuanis!")))
        .isEqualTo("NOT_COMPLETED");

    assertThat(bookings.confirm(customer, hold.getId(), "Corto arriba").getStatus())
        .isEqualTo(BookingStatus.PENDING);
    assertThat(owner.pending(ownerId)).extracting(Booking::getId).contains(hold.getId());
    assertThat(owner.act(ownerId, hold.getId(), BookingAction.ACCEPT).getStatus())
        .isEqualTo(BookingStatus.CONFIRMED);

    assertThat(code(() -> owner.act(ownerId, hold.getId(), BookingAction.COMPLETE)))
        .isEqualTo("TOO_EARLY");
    clock.set(at(9, 35));
    assertThat(owner.act(ownerId, hold.getId(), BookingAction.COMPLETE).getStatus())
        .isEqualTo(BookingStatus.COMPLETED);

    reviews.create(customer, hold.getId(), 4, "Muy bien");
    assertThat(code(() -> reviews.create(customer, hold.getId(), 5, "Otra vez")))
        .isEqualTo("ALREADY_REVIEWED");

    var business = businesses.findById(shop.business().getId()).orElseThrow();
    assertThat(business.getRatingCount()).isEqualTo(1);
    assertThat(business.ratingAverage()).isEqualTo(4.0);

    var stats = owner.stats(ownerId);
    assertThat(stats.monthCompleted()).isEqualTo(1);
    assertThat(stats.monthRevenueCrc()).isEqualTo(4000);
    assertThat(stats.monthCommissionCrc()).isEqualTo(320);
  }

  @Test
  void unDuenoNoPuedeTocarReservasDeOtroNegocio() {
    Shop mine = fixtures.shop("Mío", 9.93, -84.07);
    Shop other = fixtures.shop("Ajeno", 9.93, -84.07);
    UUID customer = fixtures.user(Role.CUSTOMER).getId();
    Booking hold = bookings.hold(customer, request(other, null, at(9, 0)));
    bookings.confirm(customer, hold.getId(), null);

    assertThat(code(() -> owner.act(mine.owner().getId(), hold.getId(), BookingAction.ACCEPT)))
        .isEqualTo("FORBIDDEN");
    assertThat(code(() -> bookings.cancel(fixtures.user(Role.CUSTOMER).getId(), hold.getId())))
        .isEqualTo("FORBIDDEN");
  }

  @Test
  void laBaseRechazaReservasSolapadasAunqueSeSalteElServicio() {
    Shop shop = fixtures.shop("Exclusión", 9.93, -84.07);
    var barber = shop.staff().getFirst();
    UUID customer = fixtures.user(Role.CUSTOMER).getId();
    bookingRepository.saveAndFlush(confirmed(shop, barber.getId(), customer, at(10, 0)));

    assertThatThrownBy(
            () -> bookingRepository.saveAndFlush(confirmed(shop, barber.getId(), customer, at(10, 15))))
        .isInstanceOf(DataIntegrityViolationException.class);
  }

  @Test
  void laBusquedaOrdenaPorDistanciaYRespetaElRadio() {
    String tag = "Cercanía-" + UUID.randomUUID().toString().substring(0, 8);
    fixtures.shop(tag + " San Pedro", 9.9327, -84.0510);
    fixtures.shop(tag + " Escazú", 9.9187, -84.1393);
    fixtures.shop(tag + " Limón", 9.9907, -83.0360);

    // Desde Barrio Escalante, radio de 25 km: Limón (≈ 113 km) queda fuera.
    var results =
        queries.search(
            new SearchCriteria(9.9339, -84.0648, 25, tag, null, null, null, null, null));

    assertThat(results).extracting(r -> r.name())
        .containsExactly(tag + " San Pedro", tag + " Escazú");
    assertThat(results.getFirst().distanceKm()).isBetween(1.0, 2.0);
    assertThat(results.getFirst().minPriceCrc()).isEqualTo(4000L);
  }

  private static Booking confirmed(Shop shop, UUID staffId, UUID customer, Instant start) {
    return Booking.withStatus(
        shop.business().getId(),
        staffId,
        shop.haircut().getId(),
        customer,
        "Corte clásico",
        "Barbero",
        4000,
        30,
        start,
        BookingStatus.CONFIRMED,
        TestClockConfig.MONDAY_8AM);
  }
}
