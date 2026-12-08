package cr.deuna.api.admin;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.setup.SecurityMockMvcConfigurers.springSecurity;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import cr.deuna.api.support.Fixtures;
import cr.deuna.api.support.IntegrationTest;
import cr.deuna.api.support.RecordingEmailSender;
import cr.deuna.api.users.Role;
import java.time.Duration;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.context.WebApplicationContext;

@IntegrationTest
class AdminIntegrationTest {

  @Autowired WebApplicationContext context;
  @Autowired Fixtures fixtures;
  @Autowired cr.deuna.api.businesses.BusinessRepository businessRepository;
  @Autowired RecordingEmailSender emails;

  MockMvc mvc;

  @BeforeEach
  void setUp() {
    mvc = MockMvcBuilders.webAppContextSetup(context).apply(springSecurity()).build();
  }

  private String tokenFor(Role role) throws Exception {
    var user = fixtures.user(role);
    String body =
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
    return "Bearer " + JsonPath.read(body, "$.accessToken");
  }

  @Test
  void soloUnAdministradorEntraAlPanel() throws Exception {
    mvc.perform(get("/api/v1/admin/overview").header("Authorization", tokenFor(Role.CUSTOMER)))
        .andExpect(status().isForbidden());
    mvc.perform(get("/api/v1/admin/overview").header("Authorization", tokenFor(Role.BUSINESS_OWNER)))
        .andExpect(status().isForbidden());
    mvc.perform(get("/api/v1/admin/overview").header("Authorization", tokenFor(Role.ADMIN)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.usersByRole.ADMIN").isNumber());
  }

  @Test
  void altaDeNegocioInvitaAlDuenoYQuedaPendienteHastaAprobarlo() throws Exception {
    String admin = tokenFor(Role.ADMIN);
    String tag = "Alta " + UUID.randomUUID().toString().substring(0, 6);
    String ownerEmail = "dueno-" + UUID.randomUUID() + "@prueba.cr";

    String created =
        mvc.perform(
                post("/api/v1/admin/businesses")
                    .header("Authorization", admin)
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(
                        """
                        {"name":"%s","ownerName":"Dueño Nuevo","ownerEmail":"%s",
                         "address":"Calle 5","district":"Carmen","canton":"San José",
                         "province":"San José","latitude":9.93,"longitude":-84.08}
                        """
                            .formatted(tag, ownerEmail)))
            .andExpect(status().isCreated())
            .andReturn()
            .getResponse()
            .getContentAsString();
    String id = JsonPath.read(created, "$.id");

    var invite = emails.awaitLastTo(ownerEmail, Duration.ofSeconds(5)).orElseThrow();
    assertThat(invite.text()).contains("/restablecer?token=").contains(tag);

    // Pendiente: no aparece en la búsqueda pública.
    mvc.perform(get("/api/v1/businesses").param("q", tag))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.length()").value(0));

    mvc.perform(post("/api/v1/admin/businesses/" + id + "/approve").header("Authorization", admin))
        .andExpect(status().isNoContent());
    mvc.perform(get("/api/v1/businesses").param("q", tag))
        .andExpect(jsonPath("$[0].name").value(tag));
  }

  @Test
  void laComisionSeConfiguraConLimites() throws Exception {
    String admin = tokenFor(Role.ADMIN);
    mvc.perform(
            put("/api/v1/admin/settings")
                .header("Authorization", admin)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"commissionBasisPoints\":5000}"))
        .andExpect(status().isBadRequest());
    mvc.perform(get("/api/v1/admin/settings").header("Authorization", admin))
        .andExpect(jsonPath("$.commissionBasisPoints").value(800));
    mvc.perform(get("/api/v1/admin/promotions").header("Authorization", admin))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$[?(@.name == 'Lanzamiento: barberías fundadoras')].maxPerBusinessMonth").value(16));
  }

  @Test
  void altaDeSalonDeUnasYCategoriasNoDisponibles() throws Exception {
    String admin = tokenFor(Role.ADMIN);
    String body =
        """
        {"categorySlug":"%s","name":"Salón %s","ownerName":"Dueña Nueva","ownerEmail":"%s",
         "address":"Calle 5","latitude":9.93,"longitude":-84.08}
        """;
    String created =
        mvc.perform(
                post("/api/v1/admin/businesses")
                    .header("Authorization", admin)
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(body.formatted("unas", UUID.randomUUID(), "u-" + UUID.randomUUID() + "@prueba.cr")))
            .andExpect(status().isCreated())
            .andReturn()
            .getResponse()
            .getContentAsString();
    UUID id = UUID.fromString(JsonPath.read(created, "$.id"));
    assertThat(businessRepository.findById(id).orElseThrow().getCategorySlug()).isEqualTo("unas");

    // "spa" existe pero todavía no está activa.
    mvc.perform(
            post("/api/v1/admin/businesses")
                .header("Authorization", admin)
                .contentType(MediaType.APPLICATION_JSON)
                .content(body.formatted("spa", UUID.randomUUID(), "s-" + UUID.randomUUID() + "@prueba.cr")))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.code").value("CATEGORY_NOT_AVAILABLE"));
  }
}
