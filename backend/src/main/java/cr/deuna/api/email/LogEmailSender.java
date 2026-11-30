package cr.deuna.api.email;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/**
 * Desarrollo y demo: no envía nada, solo registra el asunto y el texto (con los enlaces), para
 * poder probar la verificación y la recuperación de contraseña sin un proveedor de correo.
 * El perfil prod nunca usa esta clase.
 */
public class LogEmailSender implements EmailSender {

  private static final Logger log = LoggerFactory.getLogger(LogEmailSender.class);

  @Override
  public void send(EmailMessage message) {
    log.info(
        "[correo no enviado: proveedor 'log'] Para: {} | Asunto: {}\n{}",
        message.to(),
        message.subject(),
        message.text());
  }
}
