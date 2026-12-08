package cr.deuna.api.businesses;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class ServiceKindTest {

  @Test
  void cadaTipoCorrespondeASuCategoria() {
    assertThat(ServiceKind.FADE.fits("barberia")).isTrue();
    assertThat(ServiceKind.FADE.fits("unas")).isFalse();
    assertThat(ServiceKind.SEMIPERMANENTE.fits("unas")).isTrue();
    assertThat(ServiceKind.PEDICURA.fits("barberia")).isFalse();
    assertThat(ServiceKind.OTRO.fits("unas")).isTrue();
    assertThat(ServiceKind.OTRO.fits("barberia")).isTrue();
    assertThat(ServiceKind.MANICURA.categorySlug()).isEqualTo("unas");
  }
}
