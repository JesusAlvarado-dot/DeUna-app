package cr.deuna.api.defense;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import cr.deuna.api.shared.ApiException;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;

class DefenseUnitTest {

  @Test
  void politicaDeContrasenas() {
    for (String weak :
        new String[] {"password", "PASSWORD2024", "qwerty123", "aaaaaaaa", "abcdefgh", "87654321"}) {
      assertThatThrownBy(() -> PasswordPolicy.check(weak, "ana@prueba.cr"))
          .as(weak)
          .isInstanceOf(ApiException.class);
    }
    assertThatThrownBy(() -> PasswordPolicy.check("josemora-1990", "josemora@prueba.cr"))
        .hasMessageContaining("correo");
    for (String ok : new String[] {"clave-segura-1", "DeunaDemo2026", "mi perro come tortillas"}) {
      assertThatCode(() -> PasswordPolicy.check(ok, "ana@prueba.cr")).doesNotThrowAnyException();
    }
  }

  @Test
  void rutasTrampa() {
    assertThat(TrapFilter.isBait("/.env")).isTrue();
    assertThat(TrapFilter.isBait("/.env.production")).isTrue();
    assertThat(TrapFilter.isBait("/wp-admin/install.php")).isTrue();
    assertThat(TrapFilter.isBait("/actuator/env")).isTrue();
    // Las rutas reales nunca son trampa.
    for (String real :
        new String[] {
          "/api/v1/businesses", "/api/v1/admin/overview", "/actuator/health", "/uploads/a.jpg",
          "/api/v1/auth/login", "/api/v1/me/bookings"
        }) {
      assertThat(TrapFilter.isBait(real)).as(real).isFalse();
    }
  }

  @Test
  void sondeos() {
    assertThat(TrapFilter.probe(query("q=%27%20OR%201%3D1"))).isNotNull();
    assertThat(TrapFilter.probe(query("q=1 UNION ALL SELECT password FROM users"))).isNotNull();
    assertThat(TrapFilter.probe(query("x=%2524%257Bjndi:ldap://evil%257D"))).isNotNull();
    // Búsquedas normales, con tildes, apóstrofes y números.
    for (String normal :
        new String[] {"q=barbería don chepe", "q=O'Higgins", "q=corte+y+barba", "lat=9.93&lng=-84.08"}) {
      assertThat(TrapFilter.probe(query(normal))).as(normal).isNull();
    }
  }

  private static MockHttpServletRequest query(String query) {
    var request = new MockHttpServletRequest("GET", "/api/v1/businesses");
    request.setQueryString(query);
    request.addHeader("User-Agent", "Mozilla/5.0");
    return request;
  }
}
