package cr.deuna.api.email;

import cr.deuna.api.config.DeunaProperties;
import java.util.Locale;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class EmailConfig {

  @Bean
  public EmailSender emailSender(DeunaProperties properties) {
    var email = properties.email();
    return switch (email.provider().toLowerCase(Locale.ROOT)) {
      case "brevo" -> new BrevoEmailSender(email.brevoApiKey(), email.fromEmail(), email.fromName());
      case "log" -> new LogEmailSender();
      default ->
          throw new IllegalStateException(
              "deuna.email.provider desconocido: " + email.provider() + " (usá log o brevo)");
    };
  }
}
