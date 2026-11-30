package cr.deuna.api.email;

import cr.deuna.api.email.EmailSender.EmailMessage;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionalEventListener;

/**
 * Cola de salida: los servicios piden enviar un correo y este se manda en segundo plano DESPUÉS
 * de confirmar la transacción (si la operación falla, no sale ningún correo). Un fallo del
 * proveedor se registra pero no rompe la operación del usuario.
 */
@Component
public class EmailOutbox {

  private static final Logger log = LoggerFactory.getLogger(EmailOutbox.class);

  public record OutgoingEmail(EmailMessage message) {}

  private final ApplicationEventPublisher events;
  private final EmailSender sender;

  public EmailOutbox(ApplicationEventPublisher events, EmailSender sender) {
    this.events = events;
    this.sender = sender;
  }

  public void enqueue(EmailMessage message) {
    events.publishEvent(new OutgoingEmail(message));
  }

  @Async
  @TransactionalEventListener(fallbackExecution = true)
  public void deliver(OutgoingEmail email) {
    try {
      sender.send(email.message());
    } catch (RuntimeException e) {
      // No se registra el correo del destinatario: solo el asunto y el error.
      log.error("No se pudo enviar el correo '{}': {}", email.message().subject(), e.getMessage());
    }
  }
}
