package cr.deuna.api.email;

import java.time.Duration;
import java.util.List;
import java.util.Map;
import org.springframework.http.MediaType;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.web.client.RestClient;

/**
 * Correo transaccional con Brevo (API v3, {@code POST /v3/smtp/email}).
 * Requiere {@code DEUNA_BREVO_API_KEY} y un remitente verificado en Brevo ({@code DEUNA_EMAIL_FROM}).
 */
public class BrevoEmailSender implements EmailSender {

  private static final String ENDPOINT = "https://api.brevo.com/v3/smtp/email";

  private final RestClient client;
  private final String fromEmail;
  private final String fromName;

  public BrevoEmailSender(String apiKey, String fromEmail, String fromName) {
    if (apiKey == null || apiKey.isBlank()) {
      throw new IllegalStateException("Falta DEUNA_BREVO_API_KEY para enviar correos con Brevo.");
    }
    var timeouts = new SimpleClientHttpRequestFactory();
    timeouts.setConnectTimeout(Duration.ofSeconds(5));
    timeouts.setReadTimeout(Duration.ofSeconds(15));
    this.client =
        RestClient.builder()
            .requestFactory(timeouts)
            .defaultHeader("api-key", apiKey)
            .defaultHeader("accept", MediaType.APPLICATION_JSON_VALUE)
            .build();
    this.fromEmail = fromEmail;
    this.fromName = fromName;
  }

  @Override
  public void send(EmailMessage message) {
    Map<String, Object> body =
        Map.of(
            "sender", Map.of("name", fromName, "email", fromEmail),
            "to", List.of(Map.of("email", message.to(), "name", message.toName())),
            "subject", message.subject(),
            "htmlContent", message.html(),
            "textContent", message.text());
    client
        .post()
        .uri(ENDPOINT)
        .contentType(MediaType.APPLICATION_JSON)
        .body(body)
        .retrieve()
        .toBodilessEntity();
  }
}
