package cr.deuna.api.config;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import cr.deuna.api.email.EmailTemplates;
import cr.deuna.api.shared.ApiException;
import cr.deuna.api.storage.CloudinaryImageStorage;
import cr.deuna.api.storage.ImageValidator;
import cr.deuna.api.support.MutableClock;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockFilterChain;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

class PlatformUnitTest {

  private static DeunaProperties props(int limit) {
    return new DeunaProperties(
        "America/Costa_Rica",
        "CRC",
        "https://deuna.cr",
        "https://deuna.cr",
        "",
        new DeunaProperties.Booking(10, 30, 30, 30, false, 5),
        new DeunaProperties.Security("", 72, 8, true),
        new DeunaProperties.Cors(List.of()),
        new DeunaProperties.RateLimit(limit, 600),
        new DeunaProperties.Email("log", "a@b.cr", "DEUNA", ""),
        new DeunaProperties.Storage("local", "uploads", "", "", "", 10),
        new DeunaProperties.Demo(false, ""),
        new DeunaProperties.EmbeddedDb(false, 0, "", false),
        new DeunaProperties.Legal("", "", "", ""),
        new DeunaProperties.Defense(true, List.of(), 100, 60, 5, 15, 90, 10));
  }

  private static int post(RateLimitFilter filter, String ip, String uri) throws Exception {
    var request = new MockHttpServletRequest("POST", uri);
    request.setRemoteAddr(ip);
    var response = new MockHttpServletResponse();
    filter.doFilter(request, response, new MockFilterChain());
    return response.getStatus();
  }

  @Test
  void elLimiteDeIntentosCortaPorIpYRutaYSeReiniciaConLaVentana() throws Exception {
    var clock = new MutableClock(Instant.parse("2030-01-07T14:00:00Z"), TimeConfig.COSTA_RICA);
    var filter =
        new RateLimitFilter(
            props(2), clock, org.mockito.Mockito.mock(cr.deuna.api.defense.ThreatMonitor.class));

    assertThat(post(filter, "1.1.1.1", "/api/v1/auth/login")).isEqualTo(200);
    assertThat(post(filter, "1.1.1.1", "/api/v1/auth/login")).isEqualTo(200);
    assertThat(post(filter, "1.1.1.1", "/api/v1/auth/login")).isEqualTo(429);
    // Otra IP u otra ruta no se ven afectadas.
    assertThat(post(filter, "2.2.2.2", "/api/v1/auth/login")).isEqualTo(200);
    assertThat(post(filter, "1.1.1.1", "/api/v1/auth/register")).isEqualTo(200);
    // Rutas no sensibles no cuentan.
    assertThat(post(filter, "1.1.1.1", "/api/v1/bookings/holds")).isEqualTo(200);

    clock.advance(java.time.Duration.ofMinutes(11));
    assertThat(post(filter, "1.1.1.1", "/api/v1/auth/login")).isEqualTo(200);
  }

  @Test
  void laFirmaDeCloudinaryCoincideConElEjemploOficial() {
    // Ejemplo de la documentación de Cloudinary (firma de parámetros con secreto "abcd").
    var storage =
        new CloudinaryImageStorage(
            "demo", "1234", "abcd", new MutableClock(Instant.EPOCH, TimeConfig.COSTA_RICA));
    Map<String, String> params = new TreeMap<>();
    params.put("eager", "w_400,h_300,c_pad|w_260,h_200,c_crop");
    params.put("public_id", "sample_image");
    params.put("timestamp", "1315060510");

    assertThat(storage.sign(params)).isEqualTo("bfd09f95f331f558cbd1320e67aa8d488770583e");
  }

  @Test
  void soloSeAceptanImagenesRealesDeHasta5Mb() {
    byte[] jpeg = {(byte) 0xFF, (byte) 0xD8, (byte) 0xFF, 0x00};
    byte[] webp = "RIFF0000WEBPVP8 ".getBytes();
    assertThat(ImageValidator.detect(jpeg)).isEqualTo("image/jpeg");
    assertThat(ImageValidator.detect(webp)).isEqualTo("image/webp");
    assertThatThrownBy(() -> ImageValidator.detect("GIF89a".getBytes()))
        .isInstanceOf(ApiException.class);
    assertThatThrownBy(() -> ImageValidator.detect(new byte[ImageValidator.MAX_BYTES + 1]))
        .isInstanceOf(ApiException.class)
        .extracting(e -> ((ApiException) e).code())
        .isEqualTo("IMAGE_TOO_LARGE");
  }

  @Test
  void lasPlantillasEscapanLoQueEscribeElUsuario() {
    var message =
        EmailTemplates.build(
            "a@b.cr",
            "<b>Ana</b>",
            "Asunto",
            "Hola <script>alert(1)</script>",
            "Abrir",
            "https://deuna.cr/x?token=abc",
            "Texto con \"comillas\" & <etiquetas>");

    assertThat(message.html()).doesNotContain("<script>").contains("&lt;script&gt;");
    assertThat(message.html()).contains("&amp;").contains("&lt;etiquetas&gt;");
    assertThat(message.text()).contains("https://deuna.cr/x?token=abc");
  }
}
