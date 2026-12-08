package cr.deuna.api.auth;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.setup.SecurityMockMvcConfigurers.springSecurity;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import cr.deuna.api.support.Fixtures;
import cr.deuna.api.support.IntegrationTest;
import cr.deuna.api.support.RecordingEmailSender;
import java.time.Duration;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.context.WebApplicationContext;

/** Cuentas: verificación de correo, recuperación de contraseña, eliminación y fotos. */
@IntegrationTest
class AccountIntegrationTest {

  private static final Duration WAIT = Duration.ofSeconds(5);

  @Autowired WebApplicationContext context;
  @Autowired RecordingEmailSender emails;
  @Autowired Fixtures fixtures;

  MockMvc mvc;

  @BeforeEach
  void setUp() {
    mvc = MockMvcBuilders.webAppContextSetup(context).apply(springSecurity()).build();
  }

  private String register(String email, String password) throws Exception {
    String body =
        """
        {"email":"%s","password":"%s","fullName":"Valeria Prueba","acceptTerms":true}
        """
            .formatted(email, password);
    String json =
        mvc.perform(
                post("/api/v1/auth/register").contentType(MediaType.APPLICATION_JSON).content(body))
            .andExpect(status().isCreated())
            .andExpect(jsonPath("$.user.emailVerified").value(false))
            .andReturn()
            .getResponse()
            .getContentAsString();
    return JsonPath.read(json, "$.accessToken");
  }

  private String json(String template, Object... args) {
    return template.formatted(args);
  }

  @Test
  void elRegistroPideAceptarTerminos() throws Exception {
    mvc.perform(
            post("/api/v1/auth/register")
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"email\":\"t-%s@prueba.cr\",\"password\":\"clave-segura-1\",\"fullName\":\"X\"}"
                        .formatted(UUID.randomUUID())))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.fields.acceptTerms").exists());
  }

  @Test
  void alRegistrarseLlegaElCorreoYElEnlaceVerificaUnaSolaVez() throws Exception {
    String email = "verifica-" + UUID.randomUUID() + "@prueba.cr";
    register(email, "clave-segura-1");

    var message = emails.awaitLastTo(email, WAIT).orElseThrow();
    assertThat(message.subject()).contains("Confirmá tu correo");
    assertThat(message.text()).contains("/verificar?token=");
    String token = RecordingEmailSender.tokenOf(message);

    mvc.perform(
            post("/api/v1/auth/verify-email")
                .contentType(MediaType.APPLICATION_JSON)
                .content(json("{\"token\":\"%s\"}", token)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.emailVerified").value(true));

    mvc.perform(
            post("/api/v1/auth/verify-email")
                .contentType(MediaType.APPLICATION_JSON)
                .content(json("{\"token\":\"%s\"}", token)))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.code").value("INVALID_TOKEN"));
  }

  @Test
  void recuperarContrasenaNoRevelaCuentasYCambiaLaClave() throws Exception {
    String unknown = "nadie-" + UUID.randomUUID() + "@prueba.cr";
    mvc.perform(
            post("/api/v1/auth/forgot-password")
                .contentType(MediaType.APPLICATION_JSON)
                .content(json("{\"email\":\"%s\"}", unknown)))
        .andExpect(status().isAccepted());

    String email = "olvido-" + UUID.randomUUID() + "@prueba.cr";
    register(email, "clave-vieja-1");
    emails.awaitLastTo(email, WAIT).orElseThrow(); // correo de verificación
    long before = emails.countTo(email);

    mvc.perform(
            post("/api/v1/auth/forgot-password")
                .contentType(MediaType.APPLICATION_JSON)
                .content(json("{\"email\":\"%s\"}", email.toUpperCase())))
        .andExpect(status().isAccepted());

    long deadline = System.currentTimeMillis() + WAIT.toMillis();
    while (emails.countTo(email) == before && System.currentTimeMillis() < deadline) {
      Thread.sleep(20);
    }
    var reset = emails.lastTo(email).orElseThrow();
    assertThat(reset.subject()).contains("Restablecé");
    assertThat(emails.countTo(unknown)).isZero();

    mvc.perform(
            post("/api/v1/auth/reset-password")
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    json(
                        "{\"token\":\"%s\",\"password\":\"clave-nueva-1\"}",
                        RecordingEmailSender.tokenOf(reset))))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.accessToken").isNotEmpty())
        .andExpect(jsonPath("$.user.emailVerified").value(true));

    mvc.perform(
            post("/api/v1/auth/login")
                .contentType(MediaType.APPLICATION_JSON)
                .content(json("{\"email\":\"%s\",\"password\":\"clave-vieja-1\"}", email)))
        .andExpect(status().isUnauthorized());
    mvc.perform(
            post("/api/v1/auth/login")
                .contentType(MediaType.APPLICATION_JSON)
                .content(json("{\"email\":\"%s\",\"password\":\"clave-nueva-1\"}", email)))
        .andExpect(status().isOk());
  }

  @Test
  void eliminarLaCuentaPideLaClaveYBorraLosDatos() throws Exception {
    String email = "borrar-" + UUID.randomUUID() + "@prueba.cr";
    String token = register(email, "clave-segura-1");

    mvc.perform(
            delete("/api/v1/me")
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"password\":\"incorrecta\"}"))
        .andExpect(status().isUnauthorized());

    mvc.perform(
            delete("/api/v1/me")
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"password\":\"clave-segura-1\"}"))
        .andExpect(status().isNoContent());

    // El token de una cuenta eliminada deja de servir (sesión revocada).
    mvc.perform(get("/api/v1/me").header("Authorization", "Bearer " + token))
        .andExpect(status().isUnauthorized());
    mvc.perform(
            post("/api/v1/auth/login")
                .contentType(MediaType.APPLICATION_JSON)
                .content(json("{\"email\":\"%s\",\"password\":\"clave-segura-1\"}", email)))
        .andExpect(status().isUnauthorized());
  }

  @Test
  void elDuenoSubeYBorraFotosValidadasPorContenido() throws Exception {
    var shop = fixtures.shop("Fotos", 9.93, -84.07);
    String login =
        mvc.perform(
                post("/api/v1/auth/login")
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(
                        json(
                            "{\"email\":\"%s\",\"password\":\"clave-segura-1\"}",
                            shop.owner().getEmail())))
            .andExpect(status().isOk())
            .andReturn()
            .getResponse()
            .getContentAsString();
    String token = JsonPath.read(login, "$.accessToken");

    byte[] png = {(byte) 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0};
    String uploaded =
        mvc.perform(
                multipart("/api/v1/owner/photos")
                    .file(new MockMultipartFile("file", "fachada.png", "image/png", png))
                    .param("caption", "Fachada")
                    .header("Authorization", "Bearer " + token))
            .andExpect(status().isCreated())
            .andExpect(jsonPath("$.caption").value("Fachada"))
            .andReturn()
            .getResponse()
            .getContentAsString();
    String url = JsonPath.read(uploaded, "$.url");
    assertThat(url).contains("/uploads/negocios/");

    // Un archivo que dice ser imagen pero no lo es se rechaza.
    mvc.perform(
            multipart("/api/v1/owner/photos")
                .file(new MockMultipartFile("file", "virus.png", "image/png", "<script>".getBytes()))
                .header("Authorization", "Bearer " + token))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.code").value("BAD_IMAGE"));

    String id = JsonPath.read(uploaded, "$.id");
    mvc.perform(delete("/api/v1/owner/photos/" + id).header("Authorization", "Bearer " + token))
        .andExpect(status().isNoContent());
  }
}
