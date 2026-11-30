package cr.deuna.api.billing;

import static org.assertj.core.api.Assertions.assertThat;

import cr.deuna.api.bookings.Booking;
import cr.deuna.api.bookings.BookingRepository;
import cr.deuna.api.bookings.BookingService;
import cr.deuna.api.bookings.BookingStatus;
import cr.deuna.api.config.TimeConfig;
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
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.simple.JdbcClient;

/** Comisión al completar y subsidio de la promoción con todos sus límites. */
@IntegrationTest
class PromotionIntegrationTest {

  private static final LocalDate MONDAY = LocalDate.of(2030, 1, 7);

  @Autowired MutableClock clock;
  @Autowired Fixtures fixtures;
  @Autowired BookingService bookingService;
  @Autowired BookingRepository bookings;
  @Autowired OwnerService owner;
  @Autowired JdbcClient jdbc;

  @BeforeEach
  void resetClock() {
    clock.set(TestClockConfig.MONDAY_8AM);
  }

  private static Instant at(int hour, int minute) {
    return ZonedDateTime.of(MONDAY.atTime(hour, minute), TimeConfig.COSTA_RICA).toInstant();
  }

  private UUID promotion(int perBusinessMonth, int perMonth, int total, long budget, Shop... shops) {
    UUID id = UUID.randomUUID();
    jdbc.sql(
            """
            INSERT INTO promotions (id, name, active, starts_on, ends_on, max_businesses,
              max_per_business_month, max_per_month, max_total, subsidy_budget_crc, launch_budget_crc)
            VALUES (:id, 'Prueba', true, DATE '2030-01-01', DATE '2030-03-31', 5, :pbm, :pm, :t, :b, :b)
            """)
        .param("id", id)
        .param("pbm", perBusinessMonth)
        .param("pm", perMonth)
        .param("t", total)
        .param("b", budget)
        .update();
    for (Shop shop : shops) {
      jdbc.sql("INSERT INTO promotion_businesses (promotion_id, business_id) VALUES (:p, :b)")
          .param("p", id)
          .param("b", shop.business().getId())
          .update();
    }
    return id;
  }

  /** Reserva, confirma y acepta citas a esas horas; luego las completa en orden. */
  private List<Booking> completeAt(Shop shop, Instant... starts) {
    UUID customer = fixtures.user(Role.CUSTOMER).getId();
    List<UUID> ids = new ArrayList<>();
    for (Instant start : starts) {
      Booking hold =
          bookingService.hold(
              customer,
              new BookingService.HoldRequest(
                  shop.business().getId(), shop.haircut().getId(), null, start));
      bookingService.confirm(customer, hold.getId(), null);
      owner.act(shop.owner().getId(), hold.getId(), BookingAction.ACCEPT);
      ids.add(hold.getId());
    }
    clock.set(at(11, 45));
    for (UUID id : ids) {
      owner.act(shop.owner().getId(), id, BookingAction.COMPLETE);
    }
    return ids.stream().map(id -> bookings.findById(id).orElseThrow()).toList();
  }

  @Test
  void laComisionEsEl8PorCientoYSeFijaAlCompletar() {
    Shop shop = fixtures.shop("Sin promo", 9.93, -84.07);

    Booking done = completeAt(shop, at(9, 0)).getFirst();

    assertThat(done.getStatus()).isEqualTo(BookingStatus.COMPLETED);
    assertThat(done.getCommissionBp()).isEqualTo(800);
    assertThat(done.getCommissionCrc()).isEqualTo(320);
    assertThat(done.isSubsidized()).isFalse();
    assertThat(owner.stats(shop.owner().getId()).monthCommissionCrc()).isEqualTo(320);
  }

  @Test
  void elSubsidioRespetaElLimitePorNegocioYMes() {
    Shop shop = fixtures.shop("Fundadora", 9.93, -84.07);
    promotion(2, 50, 50, 100_000, shop);

    var done = completeAt(shop, at(9, 0), at(9, 30), at(10, 0));

    assertThat(done).extracting(Booking::isSubsidized).containsExactly(true, true, false);
    var stats = owner.stats(shop.owner().getId());
    assertThat(stats.monthSubsidized()).isEqualTo(2);
    assertThat(stats.monthSubsidyCrc()).isEqualTo(640);
    // El negocio solo debe la comisión de la tercera.
    assertThat(stats.monthCommissionCrc()).isEqualTo(320);
  }

  @Test
  void elSubsidioNoPasaDelPresupuesto() {
    Shop shop = fixtures.shop("Presupuesto", 9.93, -84.07);
    promotion(50, 50, 50, 700, shop);

    var done = completeAt(shop, at(9, 0), at(9, 30), at(10, 0));

    // 320 + 320 = 640 ≤ 700; la tercera (960) se pasaría.
    assertThat(done).extracting(Booking::isSubsidized).containsExactly(true, true, false);
  }

  @Test
  void elLimiteMensualEsCompartidoEntreNegocios() {
    Shop a = fixtures.shop("Mes A", 9.93, -84.07);
    Shop b = fixtures.shop("Mes B", 9.93, -84.07);
    promotion(50, 2, 50, 100_000, a, b);

    var first = completeAt(a, at(9, 0), at(9, 30));
    clock.set(TestClockConfig.MONDAY_8AM);
    var second = completeAt(b, at(10, 0));

    assertThat(first).extracting(Booking::isSubsidized).containsExactly(true, true);
    assertThat(second).extracting(Booking::isSubsidized).containsExactly(false);
  }

  @Test
  void unaAusenciaNoGeneraComisionNiSubsidio() {
    Shop shop = fixtures.shop("Ausencia", 9.93, -84.07);
    promotion(50, 50, 50, 100_000, shop);
    UUID customer = fixtures.user(Role.CUSTOMER).getId();
    Booking hold =
        bookingService.hold(
            customer,
            new BookingService.HoldRequest(
                shop.business().getId(), shop.haircut().getId(), null, at(9, 0)));
    bookingService.confirm(customer, hold.getId(), null);
    owner.act(shop.owner().getId(), hold.getId(), BookingAction.ACCEPT);

    clock.set(at(9, 20));
    owner.act(shop.owner().getId(), hold.getId(), BookingAction.NO_SHOW);

    Booking noShow = bookings.findById(hold.getId()).orElseThrow();
    assertThat(noShow.getStatus()).isEqualTo(BookingStatus.NO_SHOW);
    assertThat(noShow.getCommissionCrc()).isNull();
    assertThat(owner.stats(shop.owner().getId()).monthNoShows()).isEqualTo(1);
  }
}
