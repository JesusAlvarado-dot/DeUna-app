package cr.deuna.api;

import static org.springframework.security.test.web.servlet.setup.SecurityMockMvcConfigurers.springSecurity;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import cr.deuna.api.support.Fixtures;
import cr.deuna.api.support.IntegrationTest;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.context.WebApplicationContext;

/** Seguridad y contrato HTTP: rutas públicas, 401/403, registro, login y validación. */
@IntegrationTest
class ApiSecurityIntegrationTest {

  @Autowired WebApplicationContext context;
  @Autowired Fixtures fixtures;

  MockMvc mvc;

  @BeforeEach
  void setUp() {
    mvc = MockMvcBuilders.webAppContextSetup(context).apply(springSecurity()).build();
  }

  private String register(String email) throws Exception {
    String body =
        """
        {"email":"%s","password":"clave-segura-1","fullName":"Ana Prueba","phone":"8888-1111","acceptTerms":true}
        """
            .formatted(email);
    String response =
        mvc.perform(post("/api/v1/auth/register").contentType(MediaType.APPLICATION_JSON).content(body))
            .andExpect(status().isCreated())
            .andExpect(jsonPath("$.user.role").value("CUSTOMER"))
            .andReturn()
            .getResponse()
            .getContentAsString();
    return JsonPath.read(response, "$.accessToken");
  }

  @Test
  void laBusquedaYLasCategoriasSonPublicas() throws Exception {
    mvc.perform(get("/api/v1/businesses")).andExpect(status().isOk());
    mvc.perform(get("/api/v1/categories"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$[0].slug").value("barberia"));
    mvc.perform(get("/api/v1/app-info"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.holdMinutes").value(10));
  }

  @Test
  void sinTokenLasRutasPrivadasDan401() throws Exception {
    mvc.perform(get("/api/v1/me")).andExpect(status().isUnauthorized());
    mvc.perform(get("/api/v1/me/bookings")).andExpect(status().isUnauthorized());
    mvc.perform(get("/api/v1/owner/stats")).andExpect(status().isUnauthorized());
  }

  @Test
  void registroLoginYPerfil() throws Exception {
    String email = "ana-" + UUID.randomUUID() + "@Prueba.cr";
    String token = register(email);

    mvc.perform(get("/api/v1/me").header("Authorization", "Bearer " + token))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.email").value(email.toLowerCase()))
        .andExpect(jsonPath("$.fullName").value("Ana Prueba"));

    mvc.perform(
            post("/api/v1/auth/login")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"email\":\"%s\",\"password\":\"clave-segura-1\"}".formatted(email)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.accessToken").isNotEmpty());

    mvc.perform(
            post("/api/v1/auth/register")
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"email\":\"%s\",\"password\":\"clave-segura-1\",\"fullName\":\"Otra\",\"acceptTerms\":true}"
                        .formatted(email)))
        .andExpect(status().isConflict())
        .andExpect(jsonPath("$.code").value("EMAIL_TAKEN"));
  }

  @Test
  void credencialesMalasYDatosInvalidos() throws Exception {
    mvc.perform(
            post("/api/v1/auth/login")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"email\":\"nadie@prueba.cr\",\"password\":\"incorrecta\"}"))
        .andExpect(status().isUnauthorized())
        .andExpect(jsonPath("$.code").value("BAD_CREDENTIALS"));

    mvc.perform(
            post("/api/v1/auth/register")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"email\":\"no-es-correo\",\"password\":\"corta\",\"fullName\":\"\"}"))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.code").value("VALIDATION"))
        .andExpect(jsonPath("$.fields.email").exists())
        .andExpect(jsonPath("$.fields.password").exists());
  }

  @Test
  void unClienteNoEntraAlPanelDelNegocio() throws Exception {
    String token = register("cliente-" + UUID.randomUUID() + "@prueba.cr");

    mvc.perform(get("/api/v1/owner/stats").header("Authorization", "Bearer " + token))
        .andExpect(status().isForbidden());
  }

  @Test
  void fichaYDisponibilidadPublicas() throws Exception {
    var shop = fixtures.shop("Ficha HTTP", 9.93, -84.07);
    String id = shop.business().getId().toString();

    mvc.perform(get("/api/v1/businesses/" + id))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.name").value("Ficha HTTP"))
        .andExpect(jsonPath("$.services[0].priceCrc").value(4000))
        .andExpect(jsonPath("$.staff.length()").value(2));

    mvc.perform(
            get("/api/v1/businesses/" + id + "/availability")
                .param("serviceId", shop.haircut().getId().toString())
                .param("date", "2030-01-07"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.slots[0].time").value("09:00"));

    mvc.perform(get("/api/v1/businesses/" + UUID.randomUUID()))
        .andExpect(status().isNotFound())
        .andExpect(jsonPath("$.code").value("NOT_FOUND"));
  }
}
