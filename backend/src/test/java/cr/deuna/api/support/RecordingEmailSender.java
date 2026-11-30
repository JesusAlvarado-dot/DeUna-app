package cr.deuna.api.support;

import cr.deuna.api.email.EmailSender;
import java.time.Duration;
import java.util.List;
import java.util.Optional;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.regex.Pattern;

/** Guarda los correos en memoria para que las pruebas lean sus enlaces. */
public class RecordingEmailSender implements EmailSender {

  private static final Pattern TOKEN = Pattern.compile("token=([A-Za-z0-9_-]+)");

  private final List<EmailMessage> sent = new CopyOnWriteArrayList<>();

  @Override
  public void send(EmailMessage message) {
    sent.add(message);
  }

  /** Espera (el envío es asíncrono) el último correo para ese destinatario. */
  public Optional<EmailMessage> awaitLastTo(String email, Duration timeout) {
    long deadline = System.nanoTime() + timeout.toNanos();
    while (System.nanoTime() < deadline) {
      Optional<EmailMessage> found = lastTo(email);
      if (found.isPresent()) {
        return found;
      }
      try {
        Thread.sleep(20);
      } catch (InterruptedException e) {
        Thread.currentThread().interrupt();
        break;
      }
    }
    return lastTo(email);
  }

  public Optional<EmailMessage> lastTo(String email) {
    for (int i = sent.size() - 1; i >= 0; i--) {
      if (sent.get(i).to().equalsIgnoreCase(email)) {
        return Optional.of(sent.get(i));
      }
    }
    return Optional.empty();
  }

  public long countTo(String email) {
    return sent.stream().filter(m -> m.to().equalsIgnoreCase(email)).count();
  }

  public static String tokenOf(EmailMessage message) {
    var matcher = TOKEN.matcher(message.text());
    if (!matcher.find()) {
      throw new AssertionError("El correo no trae token: " + message.subject());
    }
    return matcher.group(1);
  }
}
