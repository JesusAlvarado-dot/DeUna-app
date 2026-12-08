package cr.deuna.api.defense;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.setup.SecurityMockMvcConfigurers.springSecurity;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import cr.deuna.api.config.RateLimitFilter;
import cr.deuna.api.support.Fixtures;
import cr.deuna.api.support.IntegrationTest;
import cr.deuna.api.support.MutableClock;
import cr.deuna.api.users.Role;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.ThreadLocalRandom;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.context.WebApplicationContext;

/**
 * Defensa activa: trampas, credenciales señuelo, bloqueo de IPs y cuentas, sesiones revocables.
 *
 * <p>Las pruebas comunes salen de 127.0.0.1 (de confianza en el perfil "it"); estas usan IPs de
 * documentación (RFC 5737) distintas en cada prueba, porque el monitor es compartido.
 */
@IntegrationTest
class DefenseIntegrationTest {

  @Autowired WebApplicationContext context;
  @Autowired Fixtures fixtures;
  @Autowired JdbcClient jdbc;
  @Autowired MutableClock clock;
  @Autowired JwtEncoder jwtEncoder;

  MockMvc mvc;

  @BeforeEach
  void setUp() {
    mvc =
        MockMvcBuilders.webAppContextSetup(context)
            .addFilters(
                context.getBean(IpBlockFilter.class),
                context.getBean(TrapFilter.class),
                context.getBean(RateLimitFilter.class))
            .apply(springSecurity())
            .build();
  }

  private static String newIp() {
    var r = ThreadLocalRandom.current();
    return "198.51." + r.nextInt(1, 255) + "." + r.nextInt(1, 255);
  }

  private static RequestPostProcessor from(String ip) {
    return request -> {
      request.setRemoteAddr(ip);
      return request;
    };
  }

  private String register(String email, String password) throws Exception {
    String body =
        """
        {"email":"%s","password":"%s","fullName":"Ana Prueba","acceptTerms":true}
        """
            .formatted(email, password);
    String response =
        mvc.perform(
                post("/api/v1/auth/register").contentType(MediaType.APPLICATION_JSON).content(body))
            .andExpect(status().isCreated())
            .andReturn()
            .getResponse()
            .getContentAsString();
    return JsonPath.read(response, "$.accessToken");
  }

  private String login(String email, String password) throws Exception {
    String response =
        mvc.perform(
                post("/api/v1/auth/login")
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(
                        "{\"email\":\"%s\",\"password\":\"%s\"}".formatted(email, password)))
            .andExpect(status().isOk())
            .andReturn()
            .getResponse()
            .getContentAsString();
    return JsonPath.read(response, "$.accessToken");
  }

  private String adminToken() throws Exception {
    return login(fixtures.user(Role.ADMIN).getEmail(), "clave-segura-1");
  }

  private int events(String ip, ThreatKind kind) {
    return jdbc.sql("SELECT count(*) FROM security_events WHERE ip = :ip AND kind = :kind")
        .param("ip", ip)
        .param("kind", kind.name())
        .query(Integer.class)
        .single();
  }

  private void assertBlocked(String ip) throws Exception {
    mvc.perform(get("/api/v1/categories").with(from(ip)))
        .andExpect(status().isForbidden())
        .andExpect(jsonPath("$.code").value("ACCESS_BLOCKED"));
  }

  private void assertOpen(String ip) throws Exception {
    mvc.perform(get("/api/v1/categories").with(from(ip))).andExpect(status().isOk());
  }

  private static String envValue(String env, String key) {
    return env.lines()
        .filter(l -> l.startsWith(key + "="))
        .map(l -> l.substring(key.length() + 1))
        .findFirst()
        .orElseThrow();
  }

  // ---------- Trampas ----------

  @Test
  void elEnvFalsoDevuelveSenuelosYBloqueaLaIp() throws Exception {
    String attacker = newIp();
    String neighbour = newIp();

    String env =
        mvc.perform(get("/.env").with(from(attacker)))
            .andExpect(status().isOk())
            .andReturn()
            .getResponse()
            .getContentAsString();
    assertThat(envValue(env, "ADMIN_EMAIL")).startsWith("soporte.interno.");
    assertThat(envValue(env, "INTERNAL_API_KEY")).startsWith("dk_live_");

    assertBlocked(attacker);
    assertOpen(neighbour);
    assertThat(events(attacker, ThreatKind.HONEYPOT)).isEqualTo(1);
    assertThat(events(attacker, ThreatKind.IP_BLOCKED)).isEqualTo(1);

    // La administración la desbloquea desde el panel.
    mvc.perform(
            post("/api/v1/admin/security/unblock")
                .header("Authorization", "Bearer " + adminToken())
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"ip\":\"%s\"}".formatted(attacker)))
        .andExpect(status().isNoContent());
    assertOpen(attacker);
  }

  @Test
  void unaRutaTrampaDeLaApiResponde404ComoCualquierOtraPeroBloquea() throws Exception {
    String attacker = newIp();

    mvc.perform(get("/api/v1/internal/backup").with(from(attacker)))
        .andExpect(status().isNotFound())
        .andExpect(jsonPath("$.code").value("NOT_FOUND"));
    assertBlocked(attacker);

    String wordpress = newIp();
    mvc.perform(get("/wp-login.php").with(from(wordpress))).andExpect(status().isNotFound());
    assertBlocked(wordpress);
  }

  @Test
  void usarLasCredencialesSenueloDelaOtraIpTambienBloquea() throws Exception {
    String env =
        mvc.perform(get("/.env").with(from(newIp())))
            .andReturn()
            .getResponse()
            .getContentAsString();

    // Otra conexión intenta entrar con el correo y la clave del archivo robado.
    String second = newIp();
    mvc.perform(
            post("/api/v1/auth/login")
                .with(from(second))
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"email\":\"%s\",\"password\":\"%s\"}"
                        .formatted(envValue(env, "ADMIN_EMAIL"), envValue(env, "ADMIN_PASSWORD"))))
        .andExpect(status().isUnauthorized())
        .andExpect(jsonPath("$.code").value("BAD_CREDENTIALS"));
    assertThat(events(second, ThreatKind.HONEYTOKEN)).isEqualTo(1);
    assertBlocked(second);

    // Y una tercera usa la llave interna.
    String third = newIp();
    mvc.perform(
            get("/api/v1/me")
                .with(from(third))
                .header("X-Api-Key", envValue(env, "INTERNAL_API_KEY")))
        .andExpect(status().isUnauthorized());
    assertBlocked(third);
  }

  @Test
  void losSondeosDeInyeccionYLasHerramientasDeAtaqueQuedanRegistrados() throws Exception {
    String ip = newIp();
    mvc.perform(get("/api/v1/businesses?q={q}", "' or 1=1 --").with(from(ip)))
        .andExpect(status().isOk());
    mvc.perform(get("/api/v1/categories").with(from(ip)).header("User-Agent", "sqlmap/1.8"))
        .andExpect(status().isOk());
    assertThat(events(ip, ThreatKind.INJECTION_PROBE)).isGreaterThanOrEqualTo(1);

    // Cuatro sondeos (25 puntos cada uno) bloquean.
    mvc.perform(get("/api/v1/categories?x={x}", "${jndi:ldap://x}").with(from(ip)));
    mvc.perform(get("/api/v1/categories?x={x}", "../../etc/passwd").with(from(ip)));
    assertBlocked(ip);
  }

  // ---------- Tokens ----------

  @Test
  void losTokensManipuladosSumanPuntosHastaBloquear() throws Exception {
    String token = register("tok-" + UUID.randomUUID() + "@prueba.cr", "clave-segura-1");
    String[] parts = token.split("\\.");
    char last = parts[2].charAt(parts[2].length() - 2);
    String badSignature =
        parts[0]
            + "."
            + parts[1]
            + "."
            + parts[2].substring(0, parts[2].length() - 2)
            + (last == 'A' ? 'B' : 'A')
            + parts[2].charAt(parts[2].length() - 1);
    String algNone =
        Base64.getUrlEncoder().withoutPadding().encodeToString("{\"alg\":\"none\"}".getBytes())
            + "."
            + parts[1]
            + ".";

    String ip = newIp();
    mvc.perform(get("/api/v1/me").with(from(ip)).header("Authorization", "Bearer " + badSignature))
        .andExpect(status().isUnauthorized());
    mvc.perform(get("/api/v1/me").with(from(ip)).header("Authorization", "Bearer " + algNone))
        .andExpect(status().isUnauthorized());
    assertThat(events(ip, ThreatKind.TAMPERED_TOKEN)).isGreaterThanOrEqualTo(1);
    assertOpen(ip);

    mvc.perform(get("/api/v1/me").with(from(ip)).header("Authorization", "Bearer " + badSignature));
    mvc.perform(get("/api/v1/me").with(from(ip)).header("Authorization", "Bearer " + algNone));
    assertBlocked(ip);
  }

  @Test
  void unClienteEnElPanelDeAdministracionQuedaRegistrado() throws Exception {
    String token = register("esc-" + UUID.randomUUID() + "@prueba.cr", "clave-segura-1");
    String ip = newIp();

    mvc.perform(
            get("/api/v1/admin/security").with(from(ip)).header("Authorization", "Bearer " + token))
        .andExpect(status().isForbidden());

    assertThat(events(ip, ThreatKind.PRIVILEGE_ESCALATION)).isEqualTo(1);
    UUID who =
        jdbc.sql(
                "SELECT user_id FROM security_events WHERE ip = :ip AND kind = 'PRIVILEGE_ESCALATION'")
            .param("ip", ip)
            .query(UUID.class)
            .single();
    assertThat(who).isNotNull();
  }

  // ---------- Sesiones revocables ----------

  @Test
  void cambiarLaContrasenaCierraLasOtrasSesiones() throws Exception {
    String email = "ses-" + UUID.randomUUID() + "@prueba.cr";
    String first = register(email, "clave-segura-1");
    String second = login(email, "clave-segura-1");

    String response =
        mvc.perform(
                post("/api/v1/auth/change-password")
                    .header("Authorization", "Bearer " + first)
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(
                        "{\"currentPassword\":\"clave-segura-1\",\"newPassword\":\"otra-clave-nueva-7\"}"))
            .andExpect(status().isOk())
            .andReturn()
            .getResponse()
            .getContentAsString();
    String fresh = JsonPath.read(response, "$.accessToken");

    for (String old : List.of(first, second)) {
      mvc.perform(get("/api/v1/me").header("Authorization", "Bearer " + old))
          .andExpect(status().isUnauthorized());
    }
    mvc.perform(get("/api/v1/me").header("Authorization", "Bearer " + fresh))
        .andExpect(status().isOk());
    login(email, "otra-clave-nueva-7");

    // "Cerrar sesión en todos lados".
    mvc.perform(post("/api/v1/auth/logout-all").header("Authorization", "Bearer " + fresh))
        .andExpect(status().isNoContent());
    mvc.perform(get("/api/v1/me").header("Authorization", "Bearer " + fresh))
        .andExpect(status().isUnauthorized());
  }

  @Test
  void cambiarLaContrasenaExigeLaActual() throws Exception {
    String token = register("cur-" + UUID.randomUUID() + "@prueba.cr", "clave-segura-1");
    mvc.perform(
            post("/api/v1/auth/change-password")
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"currentPassword\":\"no-es-esta-1\",\"newPassword\":\"otra-clave-nueva-7\"}"))
        .andExpect(status().isUnauthorized())
        .andExpect(jsonPath("$.code").value("BAD_CREDENTIALS"));
    mvc.perform(get("/api/v1/me").header("Authorization", "Bearer " + token))
        .andExpect(status().isOk());
  }

  @Test
  void eliminarLaCuentaInvalidaSuToken() throws Exception {
    String token = register("del-" + UUID.randomUUID() + "@prueba.cr", "clave-segura-1");
    mvc.perform(
            delete("/api/v1/me")
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"password\":\"clave-segura-1\"}"))
        .andExpect(status().is2xxSuccessful());
    mvc.perform(get("/api/v1/me").header("Authorization", "Bearer " + token))
        .andExpect(status().isUnauthorized());
  }

  @Test
  void unTokenBienFirmadoPeroSinVersionDeSesionNoSirve() throws Exception {
    var user = fixtures.user(Role.CUSTOMER);
    Instant now = clock.instant();
    var claims =
        JwtClaimsSet.builder()
            .issuer("deuna-api")
            .subject(user.getId().toString())
            .issuedAt(now)
            .expiresAt(now.plus(Duration.ofHours(1)))
            .claim("roles", List.of("CUSTOMER"))
            .build();
    String token =
        jwtEncoder
            .encode(JwtEncoderParameters.from(JwsHeader.with(MacAlgorithm.HS256).build(), claims))
            .getTokenValue();
    mvc.perform(get("/api/v1/me").header("Authorization", "Bearer " + token))
        .andExpect(status().isUnauthorized());

    // Con la versión correcta pero otro rol (alguien se "ascendió" a sí mismo): tampoco.
    var admin =
        JwtClaimsSet.builder()
            .issuer("deuna-api")
            .subject(user.getId().toString())
            .issuedAt(now)
            .expiresAt(now.plus(Duration.ofHours(1)))
            .claim("roles", List.of("ADMIN"))
            .claim("sv", 0)
            .build();
    String promoted =
        jwtEncoder
            .encode(JwtEncoderParameters.from(JwsHeader.with(MacAlgorithm.HS256).build(), admin))
            .getTokenValue();
    mvc.perform(get("/api/v1/admin/overview").header("Authorization", "Bearer " + promoted))
        .andExpect(status().isUnauthorized());
  }

  @Test
  void laSesionDeAdministracionDuraMenos() throws Exception {
    var admin = fixtures.user(Role.ADMIN);
    String response =
        mvc.perform(
                post("/api/v1/auth/login")
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(
                        "{\"email\":\"%s\",\"password\":\"clave-segura-1\"}"
                            .formatted(admin.getEmail())))
            .andExpect(status().isOk())
            .andReturn()
            .getResponse()
            .getContentAsString();
    Instant expires = Instant.parse(JsonPath.read(response, "$.expiresAt"));
    assertThat(Duration.between(clock.instant(), expires)).isEqualTo(Duration.ofHours(8));
  }

  // ---------- Bloqueo de cuentas ----------

  @Test
  void cincoClavesMalasBloqueanElCorreoAunqueNoExista() throws Exception {
    String email = "lock-" + UUID.randomUUID() + "@prueba.cr";
    register(email, "clave-segura-1");
    String ghost = "nadie-" + UUID.randomUUID() + "@prueba.cr";
    String ip = newIp();
    Instant start = clock.instant();
    try {
      for (String target : List.of(email, ghost)) {
        for (int i = 0; i < 5; i++) {
          mvc.perform(
                  post("/api/v1/auth/login")
                      .with(from(ip))
                      .contentType(MediaType.APPLICATION_JSON)
                      .content("{\"email\":\"%s\",\"password\":\"mala-clave-%d\"}".formatted(target, i)))
              .andExpect(status().isUnauthorized());
        }
        // Ni con la clave correcta: misma respuesta exista o no la cuenta.
        mvc.perform(
                post("/api/v1/auth/login")
                    .with(from(ip))
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(
                        "{\"email\":\"%s\",\"password\":\"clave-segura-1\"}".formatted(target)))
            .andExpect(status().isTooManyRequests())
            .andExpect(jsonPath("$.code").value("ACCOUNT_LOCKED"));
      }

      clock.advance(Duration.ofMinutes(16));
      login(email, "clave-segura-1");
    } finally {
      clock.set(start);
    }
  }

  // ---------- Contraseñas ----------

  @Test
  void seRechazanLasContrasenasFaciles() throws Exception {
    for (String weak : List.of("Password123!", "12345678", "costarica2024", "Contraseña1")) {
      mvc.perform(
              post("/api/v1/auth/register")
                  .contentType(MediaType.APPLICATION_JSON)
                  .content(
                      """
                      {"email":"weak-%s@prueba.cr","password":"%s","fullName":"Ana","acceptTerms":true}
                      """
                          .formatted(UUID.randomUUID(), weak)))
          .andExpect(status().isBadRequest())
          .andExpect(jsonPath("$.code").value("WEAK_PASSWORD"));
    }
    mvc.perform(
            post("/api/v1/auth/register")
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    """
                    {"email":"mariaflores@prueba.cr","password":"mariaflores99","fullName":"María","acceptTerms":true}
                    """))
        .andExpect(status().isBadRequest())
        .andExpect(content().string(org.hamcrest.Matchers.containsString("correo")));
  }

  // ---------- Panel ----------

  @Test
  void elPanelDeSeguridadMuestraBloqueosYEventos() throws Exception {
    String attacker = newIp();
    mvc.perform(get("/.git/config").with(from(attacker))).andExpect(status().isNotFound());
    String admin = adminToken();

    mvc.perform(get("/api/v1/admin/security").header("Authorization", "Bearer " + admin))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.enabled").value(true))
        .andExpect(jsonPath("$.blocked[?(@.ip == '%s')]".formatted(attacker)).exists())
        .andExpect(jsonPath("$.events[0].label").isNotEmpty());

    // Bloqueo manual.
    String manual = newIp();
    mvc.perform(
            post("/api/v1/admin/security/block")
                .header("Authorization", "Bearer " + admin)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"ip\":\"%s\",\"reason\":\"bot de reservas\"}".formatted(manual)))
        .andExpect(status().isNoContent());
    assertBlocked(manual);
  }
}
