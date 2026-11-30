package cr.deuna.api.scheduling;

import static org.assertj.core.api.Assertions.assertThat;

import cr.deuna.api.config.TimeConfig;
import cr.deuna.api.scheduling.SlotCalculator.Interval;
import cr.deuna.api.scheduling.SlotCalculator.OpeningWindow;
import cr.deuna.api.scheduling.SlotCalculator.Slot;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class SlotCalculatorTest {

  private static final LocalDate DAY = LocalDate.of(2030, 1, 7);
  private static final UUID ANA = UUID.randomUUID();
  private static final UUID LUIS = UUID.randomUUID();

  private static Instant at(int hour, int minute) {
    return ZonedDateTime.of(DAY.atTime(hour, minute), TimeConfig.COSTA_RICA).toInstant();
  }

  private static List<Slot> compute(
      OpeningWindow window, int duration, Map<UUID, List<Interval>> busy, Instant earliest) {
    return SlotCalculator.compute(
        DAY, TimeConfig.COSTA_RICA, window, duration, 30, List.of(ANA, LUIS), busy, earliest);
  }

  @Test
  void generaEspaciosCadaPasoDentroDelHorario() {
    var slots = compute(new OpeningWindow(9 * 60, 11 * 60), 30, Map.of(), Instant.EPOCH);

    assertThat(slots).extracting(Slot::startsAt)
        .containsExactly(at(9, 0), at(9, 30), at(10, 0), at(10, 30));
    assertThat(slots.getFirst().endsAt()).isEqualTo(at(9, 30));
    assertThat(slots.getFirst().freeStaffIds()).containsExactly(ANA, LUIS);
  }

  @Test
  void elServicioDebeTerminarAntesDelCierre() {
    var slots = compute(new OpeningWindow(9 * 60, 11 * 60), 60, Map.of(), Instant.EPOCH);

    assertThat(slots).extracting(Slot::startsAt).containsExactly(at(9, 0), at(9, 30), at(10, 0));
  }

  @Test
  void unBarberoOcupadoSaleDelEspacioPeroElOtroQueda() {
    var busy = Map.of(ANA, List.of(new Interval(at(9, 0), at(9, 30))));

    var slots = compute(new OpeningWindow(9 * 60, 10 * 60), 30, busy, Instant.EPOCH);

    assertThat(slots.get(0).freeStaffIds()).containsExactly(LUIS);
    assertThat(slots.get(1).freeStaffIds()).containsExactly(ANA, LUIS);
  }

  @Test
  void siTodosEstanOcupadosElEspacioDesaparece() {
    var cita = List.of(new Interval(at(9, 15), at(9, 45)));
    var busy = Map.of(ANA, cita, LUIS, cita);

    var slots = compute(new OpeningWindow(9 * 60, 10 * 60), 30, busy, Instant.EPOCH);

    // 9:00-9:30 y 9:30-10:00 se cruzan con 9:15-9:45.
    assertThat(slots).isEmpty();
  }

  @Test
  void citasPegadasNoSeCruzan() {
    var busy = Map.of(ANA, List.of(new Interval(at(9, 0), at(9, 30))), LUIS, List.of(new Interval(at(9, 0), at(9, 30))));

    var slots = compute(new OpeningWindow(9 * 60, 10 * 60), 30, busy, Instant.EPOCH);

    assertThat(slots).extracting(Slot::startsAt).containsExactly(at(9, 30));
  }

  @Test
  void noOfreceEspaciosAntesDeLaAnticipacionMinima() {
    var slots = compute(new OpeningWindow(9 * 60, 11 * 60), 30, Map.of(), at(10, 0));

    assertThat(slots).extracting(Slot::startsAt).containsExactly(at(10, 0), at(10, 30));
  }

  @Test
  void diaCerradoOSinBarberosNoTieneEspacios() {
    assertThat(compute(null, 30, Map.of(), Instant.EPOCH)).isEmpty();
    assertThat(
            SlotCalculator.compute(
                DAY,
                TimeConfig.COSTA_RICA,
                new OpeningWindow(540, 600),
                30,
                30,
                List.of(),
                Map.of(),
                Instant.EPOCH))
        .isEmpty();
  }
}
