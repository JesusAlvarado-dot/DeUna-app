package cr.deuna.api.shared;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import org.junit.jupiter.api.Test;

class MoneyTest {

  @Test
  void ochoPorCientoDeCuatroMilEsTrescientosVeinte() {
    assertThat(Money.percentOf(4_000, 800)).isEqualTo(320);
  }

  @Test
  void redondeaAlColonMasCercanoConMedioHaciaArriba() {
    assertThat(Money.percentOf(4_006, 800)).isEqualTo(320); // 320,48 → 320
    assertThat(Money.percentOf(4_019, 800)).isEqualTo(322); // 321,52 → 322
    assertThat(Money.percentOf(5, 5_000)).isEqualTo(3); //     2,50 → 3
  }

  @Test
  void ceroYCasosLimite() {
    assertThat(Money.percentOf(0, 800)).isZero();
    assertThat(Money.percentOf(80_000, 10_000)).isEqualTo(80_000);
    assertThatThrownBy(() -> Money.percentOf(-1, 800)).isInstanceOf(IllegalArgumentException.class);
  }
}
