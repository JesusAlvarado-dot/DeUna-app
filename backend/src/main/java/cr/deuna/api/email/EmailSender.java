package cr.deuna.api.email;

/** Envía un correo. Implementaciones: {@link BrevoEmailSender} (producción) y {@link LogEmailSender}. */
public interface EmailSender {

  record EmailMessage(String to, String toName, String subject, String html, String text) {}

  void send(EmailMessage message);
}
