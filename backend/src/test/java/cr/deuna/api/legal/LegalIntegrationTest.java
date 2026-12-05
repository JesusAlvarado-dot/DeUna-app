package cr.deuna.api.legal;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.setup.SecurityMockMvcConfigurers.springSecurity;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import cr.deuna.api.auth.AccountService;
import cr.deuna.api.bookings.BookingRepository;
import cr.deuna.api.bookings.BookingService;
import cr.deuna.api.bookings.BookingStatus;
import cr.deuna.api.config.TimeConfig;
import cr.deuna.api.support.Fixtures;
import cr.deuna.api.support.MutableClock;
import cr.deuna.api.support.TestClockConfig;
import java.time.LocalDate;
import java.time.ZonedDateTime;
import org.springframework.jdbc.core.simple.JdbcClient;
import cr.deuna.api.support.IntegrationTest;
import cr.deuna.api.users.Role;
import cr.deuna.api.users.User;
import cr.deuna.api.users.UserRepository;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.context.WebApplicationContext;

/** Constancia de aceptación de los textos legales y datos públicos del titular. */
@IntegrationTest
class LegalIntegrationTest {

  @Autowired WebApplicationContext context;
  @Autowired Fixtures fixtures;
  @Autowired UserRepository users;
  @Autowired MutableClock clock;
  @Autowired BookingService bookings;
  @Autowired BookingRepository bookingRepository;
  @Autowired AccountService accounts;
  @Autowired JdbcClient jdbc;

  MockMvc mvc;

  @BeforeEach
  void setUp() {
    mvc = MockMvcBuilders.webAppContextSetup(context).apply(springSecurity()).build();
  }

  private String login(User user) throws Exception {
    String json =
        mvc.perform(
                post("/api/v1/auth/login")
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(
                        "{\"email\":\"%s\",\"password\":\"clave-segura-1\"}"
                            .formatted(user.getEmail())))
            .andExpect(status().isOk())
            .andReturn()
            .getResponse()
            .getContentAsString();
    return JsonPath.read(json, "$.accessToken");
  }

  @Test
  void appInfoPublicaLasVersionesVigentesYNoInventaAlTitular() throws Exception {
    mvc.perform(get("/api/v1/app-info"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.legal.termsVersion").value(LegalVersions.TERMS))
        .andExpect(jsonPath("$.legal.businessTermsVersion").value(LegalVersions.BUSINESS_TERMS))
        .andExpect(jsonPath("$.legal.holderName").value(""))
        .andExpect(jsonPath("$.legal.holderId").value(""));
  }

  @Test
  void alRegistrarseQuedaLaVersionDeLosTerminosAceptada() throws Exception {
    String email = "legal-" + UUID.randomUUID() + "@prueba.cr";
    mvc.perform(
            post("/api/v1/auth/register")
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"email\":\"%s\",\"password\":\"clave-segura-1\",\"fullName\":\"Ana Prueba\",\"acceptTerms\":true}"
                        .formatted(email)))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.user.pendingBusinessTerms").value(false));

    User saved = users.findByEmail(email).orElseThrow();
    assertThat(saved.getAcceptedTermsVersion()).isEqualTo(LegalVersions.TERMS);
  }

  @Test
  void elDuenoAceptaLosTerminosParaEstablecimientos() throws Exception {
    User owner = fixtures.shop("Barbería Legal", 9.93, -84.08).owner();
    String token = login(owner);

    mvc.perform(get("/api/v1/me").header("Authorization", "Bearer " + token))
        .andExpect(jsonPath("$.pendingBusinessTerms").value(true));

    mvc.perform(post("/api/v1/me/business-terms").header("Authorization", "Bearer " + token))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.pendingBusinessTerms").value(false));

    User saved = users.findById(owner.getId()).orElseThrow();
    assertThat(saved.getBusinessTermsVersion()).isEqualTo(LegalVersions.BUSINESS_TERMS);
    assertThat(saved.getBusinessTermsAcceptedAt()).isNotNull();
  }

  @Test
  void unClienteNoPuedeAceptarTerminosDeEstablecimiento() throws Exception {
    User customer = fixtures.user(Role.CUSTOMER);
    mvc.perform(
            post("/api/v1/me/business-terms").header("Authorization", "Bearer " + login(customer)))
        .andExpect(status().isForbidden());
  }

  /** Lo que promete la Política de privacidad (§ 7) y "Eliminar tu cuenta". */
  @Test
  void eliminarLaCuentaAvisaAlNegocioYBorraNotasYAvisos() {
    clock.set(TestClockConfig.MONDAY_8AM);
    var shop = fixtures.shop("Barbería Privacidad", 9.93, -84.08);
    User customer = fixtures.user(Role.CUSTOMER);
    var start =
        ZonedDateTime.of(LocalDate.of(2030, 1, 7).atTime(10, 0), TimeConfig.COSTA_RICA).toInstant();
    var hold =
        bookings.hold(
            customer.getId(),
            new BookingService.HoldRequest(
                shop.business().getId(), shop.haircut().getId(), null, start));
    bookings.confirm(customer.getId(), hold.getId(), "Mi teléfono alterno es 8888-8888");

    accounts.deleteAccount(customer.getId(), "clave-segura-1");

    var saved = bookingRepository.findById(hold.getId()).orElseThrow();
    assertThat(saved.getStatus()).isEqualTo(BookingStatus.CANCELLED);
    assertThat(saved.getNotes()).isNull();
    assertThat(
            jdbc.sql("SELECT count(*) FROM notifications WHERE user_id = :id")
                .param("id", customer.getId())
                .query(Long.class)
                .single())
        .isZero();
    assertThat(
            jdbc.sql(
                    "SELECT count(*) FROM notifications WHERE user_id = :id AND type = 'BOOKING_CANCELLED'")
                .param("id", shop.owner().getId())
                .query(Long.class)
                .single())
        .isEqualTo(1);
  }
}
