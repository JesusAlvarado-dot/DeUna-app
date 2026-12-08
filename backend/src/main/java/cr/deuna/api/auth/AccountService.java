package cr.deuna.api.auth;

import cr.deuna.api.bookings.Booking;
import cr.deuna.api.bookings.BookingNotifier;
import cr.deuna.api.bookings.BookingRepository;
import cr.deuna.api.bookings.BookingStatus;
import cr.deuna.api.businesses.BusinessRepository;
import cr.deuna.api.config.DeunaProperties;
import cr.deuna.api.defense.LoginGuard;
import cr.deuna.api.defense.PasswordPolicy;
import cr.deuna.api.email.EmailOutbox;
import cr.deuna.api.email.EmailTemplates;
import cr.deuna.api.shared.ApiException;
import cr.deuna.api.users.Role;
import cr.deuna.api.users.User;
import cr.deuna.api.users.UserRepository;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Ciclo de vida de la cuenta: verificar correo, recuperar contraseña, invitar dueños y
 * administradores, y eliminar la cuenta.
 */
@Service
public class AccountService {

  private static final Logger log = LoggerFactory.getLogger(AccountService.class);
  static final Duration VERIFY_TTL = Duration.ofDays(3);
  static final Duration RESET_TTL = Duration.ofHours(1);
  static final Duration INVITE_TTL = Duration.ofDays(7);
  private static final SecureRandom RANDOM = new SecureRandom();

  private final UserRepository users;
  private final BusinessRepository businesses;
  private final BookingRepository bookings;
  private final BookingNotifier notifier;
  private final AuthTokenService tokens;
  private final EmailOutbox outbox;
  private final PasswordEncoder passwordEncoder;
  private final JdbcClient jdbc;
  private final DeunaProperties properties;
  private final LoginGuard loginGuard;
  private final Clock clock;

  public AccountService(
      UserRepository users,
      BusinessRepository businesses,
      BookingRepository bookings,
      BookingNotifier notifier,
      AuthTokenService tokens,
      EmailOutbox outbox,
      PasswordEncoder passwordEncoder,
      JdbcClient jdbc,
      DeunaProperties properties,
      LoginGuard loginGuard,
      Clock clock) {
    this.users = users;
    this.businesses = businesses;
    this.bookings = bookings;
    this.notifier = notifier;
    this.tokens = tokens;
    this.outbox = outbox;
    this.passwordEncoder = passwordEncoder;
    this.jdbc = jdbc;
    this.properties = properties;
    this.loginGuard = loginGuard;
    this.clock = clock;
  }

  // ---------- Verificación de correo ----------

  @Transactional
  public void sendVerification(User user) {
    if (user.isEmailVerified()) {
      return;
    }
    String token = tokens.issue(user.getId(), AuthToken.Purpose.VERIFY_EMAIL, VERIFY_TTL);
    outbox.enqueue(
        EmailTemplates.build(
            user.getEmail(),
            user.getFullName(),
            "Confirmá tu correo en DEUNA",
            "¡Bienvenido a DEUNA, " + firstName(user) + "!",
            "Confirmar mi correo",
            link("/verificar", token),
            "Confirmá tu correo para poder reservar. El enlace sirve por 3 días."));
  }

  @Transactional
  public void resendVerification(UUID userId) {
    sendVerification(requireUser(userId));
  }

  @Transactional
  public User verifyEmail(String token) {
    User user = requireUser(tokens.consume(token, AuthToken.Purpose.VERIFY_EMAIL));
    user.markEmailVerified(clock.instant());
    return user;
  }

  // ---------- Recuperar contraseña ----------

  /** Siempre responde igual, exista o no la cuenta (no revela qué correos están registrados). */
  @Transactional
  public void requestPasswordReset(String email) {
    users
        .findByEmail(User.normalizeEmail(email))
        .filter(u -> !u.isDeleted())
        .ifPresent(
            user -> {
              String token =
                  tokens.issue(user.getId(), AuthToken.Purpose.RESET_PASSWORD, RESET_TTL);
              outbox.enqueue(
                  EmailTemplates.build(
                      user.getEmail(),
                      user.getFullName(),
                      "Restablecé tu contraseña de DEUNA",
                      "¿Olvidaste tu contraseña?",
                      "Crear una contraseña nueva",
                      link("/restablecer", token),
                      "Recibimos un pedido para cambiar tu contraseña. El enlace sirve por 1 hora.",
                      "Si no lo pediste, ignorá este correo: tu contraseña sigue igual."));
            });
  }

  /** Cambia la contraseña con un token. Como el enlace llegó al correo, también lo verifica. */
  @Transactional
  public User resetPassword(String token, String newPassword) {
    User user = requireUser(tokens.consume(token, AuthToken.Purpose.RESET_PASSWORD));
    PasswordPolicy.check(newPassword, user.getEmail());
    user.changePassword(passwordEncoder.encode(newPassword));
    user.markEmailVerified(clock.instant());
    // Quien abrió el enlace del correo es la dueña de la cuenta: se levanta el bloqueo.
    loginGuard.clear(user.getEmail());
    log.info("Contraseña restablecida para el usuario {}", user.getId());
    return user;
  }

  /**
   * Cambia la contraseña con la actual. Los intentos con la actual incorrecta cuentan para el
   * bloqueo del correo (si no, este sería un atajo para adivinar claves con un token robado).
   */
  @Transactional
  public User changePassword(UUID userId, String currentPassword, String newPassword) {
    User user = requireUser(userId);
    loginGuard.assertNotLocked(user.getEmail());
    if (!passwordEncoder.matches(currentPassword, user.getPasswordHash())) {
      loginGuard.recordFailure(user.getEmail());
      throw new ApiException(
          HttpStatus.UNAUTHORIZED, "BAD_CREDENTIALS", "La contraseña actual no es correcta.");
    }
    PasswordPolicy.check(newPassword, user.getEmail());
    user.changePassword(passwordEncoder.encode(newPassword));
    log.info("Contraseña cambiada por el usuario {} (sesiones anteriores cerradas)", userId);
    return user;
  }

  /** Cierra todas las sesiones del usuario. */
  @Transactional
  public void revokeSessions(UUID userId) {
    requireUser(userId).revokeSessions();
    log.info("Sesiones cerradas en todos los dispositivos para el usuario {}", userId);
  }

  // ---------- Invitaciones (dueños y administradores) ----------

  /**
   * Crea una cuenta sin contraseña utilizable y envía el enlace para definirla. Si el correo ya
   * existe, se reutiliza la cuenta (solo si tiene el rol esperado).
   */
  @Transactional
  public User invite(String email, String fullName, Role role, String reason) {
    String normalized = User.normalizeEmail(email);
    User user =
        users
            .findByEmail(normalized)
            .map(
                existing -> {
                  if (existing.getRole() != role) {
                    throw ApiException.conflict(
                        "EMAIL_TAKEN",
                        "Ese correo ya tiene una cuenta con otro rol. Usá otro correo.");
                  }
                  return existing;
                })
            .orElseGet(
                () ->
                    users.save(
                        new User(
                            normalized,
                            unusableHash(),
                            fullName,
                            null,
                            role,
                            clock.instant())));
    String token = tokens.issue(user.getId(), AuthToken.Purpose.RESET_PASSWORD, INVITE_TTL);
    outbox.enqueue(
        EmailTemplates.build(
            user.getEmail(),
            user.getFullName(),
            "Te damos la bienvenida a DEUNA",
            "Activá tu cuenta de DEUNA",
            "Crear mi contraseña",
            link("/restablecer", token),
            reason,
            "El enlace sirve por 7 días. Si vence, usá \"¿Olvidaste tu contraseña?\" en la app."));
    return user;
  }

  // ---------- Eliminar cuenta ----------

  /**
   * Elimina la cuenta de un cliente: cancela sus citas futuras (avisando al negocio y a la lista de
   * espera), borra favoritos, lista de espera activa, avisos y notas de sus reservas, y anonimiza
   * sus datos. Las reseñas y citas pasadas quedan como "Usuario eliminado" (son parte del
   * historial del negocio). Debe coincidir con la Política de privacidad y "Eliminar tu cuenta".
   */
  @Transactional
  public void deleteAccount(UUID userId, String password) {
    User user = requireUser(userId);
    loginGuard.assertNotLocked(user.getEmail());
    if (!passwordEncoder.matches(password == null ? "" : password, user.getPasswordHash())) {
      loginGuard.recordFailure(user.getEmail());
      throw new ApiException(
          HttpStatus.UNAUTHORIZED, "BAD_CREDENTIALS", "La contraseña no es correcta.");
    }
    if (user.getRole() != Role.CUSTOMER) {
      throw ApiException.conflict(
          "ACCOUNT_HAS_BUSINESS",
          "Las cuentas de negocio se cierran con el equipo de DEUNA para no dejar citas sin atender.");
    }
    Instant now = clock.instant();
    for (Booking booking :
        bookings.findByCustomerIdAndStatusNotOrderByStartsAtDesc(userId, BookingStatus.EXPIRED)) {
      if (booking.getStatus() == BookingStatus.HELD) {
        booking.release(now);
      } else if (booking.canBeCancelledBy(now)) {
        booking.cancel(now);
        notifier.cancelledByCustomer(booking);
      }
    }
    // Escribir primero las cancelaciones: si no, Hibernate reescribiría las notas al confirmar.
    bookings.flush();
    jdbc.sql("UPDATE bookings SET notes = NULL WHERE customer_id = :id")
        .param("id", userId)
        .update();
    jdbc.sql("DELETE FROM notifications WHERE user_id = :id").param("id", userId).update();
    jdbc.sql("DELETE FROM favorites WHERE user_id = :id").param("id", userId).update();
    jdbc.sql("DELETE FROM waitlist_entries WHERE customer_id = :id AND status = 'ACTIVE'")
        .param("id", userId)
        .update();
    user.anonymize(unusableHash(), now);
    log.info("Cuenta {} eliminada (datos personales anonimizados)", userId);
  }

  // ---------- Utilidades ----------

  public boolean hasBusiness(UUID userId) {
    return businesses.findFirstByOwnerIdAndDeletedAtIsNullOrderByCreatedAtAsc(userId).isPresent();
  }

  private String link(String path, String token) {
    return properties.appUrl() + path + "?token=" + token;
  }

  private String unusableHash() {
    byte[] bytes = new byte[24];
    RANDOM.nextBytes(bytes);
    return passwordEncoder.encode(Base64.getEncoder().encodeToString(bytes));
  }

  private User requireUser(UUID id) {
    return users
        .findById(id)
        .filter(u -> !u.isDeleted())
        .orElseThrow(() -> ApiException.notFound("La cuenta"));
  }

  private static String firstName(User user) {
    return user.getFullName().split("\\s+")[0];
  }
}
