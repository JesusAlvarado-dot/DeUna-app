package cr.deuna.api.auth;

import cr.deuna.api.defense.LoginGuard;
import cr.deuna.api.defense.PasswordPolicy;
import cr.deuna.api.legal.LegalVersions;
import cr.deuna.api.shared.ApiException;
import cr.deuna.api.users.Role;
import cr.deuna.api.users.User;
import cr.deuna.api.users.UserRepository;
import java.time.Clock;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AuthService {

  private static final Logger log = LoggerFactory.getLogger(AuthService.class);

  /**
   * Hash de una contraseña que nadie tiene: se compara contra él cuando el correo no existe,
   * para que la respuesta tarde lo mismo y no revele qué correos están registrados.
   */
  private final String dummyHash;

  private final UserRepository users;
  private final PasswordEncoder passwordEncoder;
  private final TokenService tokens;
  private final AccountService accounts;
  private final LoginGuard loginGuard;
  private final Clock clock;

  public AuthService(
      UserRepository users,
      PasswordEncoder passwordEncoder,
      TokenService tokens,
      AccountService accounts,
      LoginGuard loginGuard,
      Clock clock) {
    this.users = users;
    this.passwordEncoder = passwordEncoder;
    this.tokens = tokens;
    this.accounts = accounts;
    this.loginGuard = loginGuard;
    this.clock = clock;
    this.dummyHash = passwordEncoder.encode("deuna-sin-usuario");
  }

  public record Session(User user, TokenService.IssuedToken token) {}

  /** Registro público: siempre crea clientes. Los dueños los da de alta DEUNA. */
  @Transactional
  public Session register(String email, String password, String fullName, String phone) {
    String normalized = User.normalizeEmail(email);
    PasswordPolicy.check(password, normalized);
    if (users.existsByEmail(normalized)) {
      throw ApiException.conflict("EMAIL_TAKEN", "Ya existe una cuenta con ese correo.");
    }
    User user =
        users.save(
            new User(
                normalized,
                passwordEncoder.encode(password),
                fullName,
                phone,
                Role.CUSTOMER,
                clock.instant()));
    user.acceptTerms(clock.instant(), LegalVersions.TERMS);
    accounts.sendVerification(user);
    log.info("Cuenta de cliente creada: {}", user.getId());
    return new Session(user, tokens.issue(user));
  }

  /** Sesión nueva para un usuario ya autenticado por otra vía (p. ej. al restablecer la clave). */
  public Session sessionFor(User user) {
    return new Session(user, tokens.issue(user));
  }

  /**
   * Sin transacción a propósito: el fallo tiene que quedar guardado en {@link LoginGuard} aunque
   * el acceso termine en error.
   */
  public Session login(String email, String password) {
    loginGuard.assertNotLocked(email);
    var user = users.findByEmail(User.normalizeEmail(email));
    String hash = user.map(User::getPasswordHash).orElse(dummyHash);
    boolean matches = passwordEncoder.matches(password, hash);
    if (user.isEmpty() || !matches) {
      loginGuard.recordFailure(email);
      throw badCredentials();
    }
    loginGuard.clear(email);
    return new Session(user.get(), tokens.issue(user.get()));
  }

  public static ApiException badCredentials() {
    return new ApiException(
        HttpStatus.UNAUTHORIZED, "BAD_CREDENTIALS", "Correo o contraseña incorrectos.");
  }
}
