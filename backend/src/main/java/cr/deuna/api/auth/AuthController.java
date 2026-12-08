package cr.deuna.api.auth;

import cr.deuna.api.businesses.BusinessRepository;
import cr.deuna.api.defense.Honeytokens;
import cr.deuna.api.defense.ThreatKind;
import cr.deuna.api.defense.ThreatMonitor;
import cr.deuna.api.legal.LegalVersions;
import cr.deuna.api.shared.ApiException;
import cr.deuna.api.shared.CurrentUser;
import cr.deuna.api.users.Role;
import cr.deuna.api.users.User;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {

  private final AuthService auth;
  private final AccountService accounts;
  private final BusinessRepository businesses;
  private final Honeytokens honeytokens;
  private final ThreatMonitor monitor;

  public AuthController(
      AuthService auth,
      AccountService accounts,
      BusinessRepository businesses,
      Honeytokens honeytokens,
      ThreatMonitor monitor) {
    this.auth = auth;
    this.accounts = accounts;
    this.businesses = businesses;
    this.honeytokens = honeytokens;
    this.monitor = monitor;
  }

  public record RegisterRequest(
      @NotBlank(message = "El correo es obligatorio.")
          @Email(message = "El correo no es válido.")
          @Size(max = 254)
          String email,
      @NotBlank(message = "La contraseña es obligatoria.")
          @Size(min = 8, max = 72, message = "La contraseña debe tener entre 8 y 72 caracteres.")
          String password,
      @NotBlank(message = "El nombre es obligatorio.") @Size(max = 120) String fullName,
      @Size(max = 30)
          @Pattern(regexp = "^[0-9 +()-]*$", message = "El teléfono solo puede tener números.")
          String phone,
      @NotNull(message = "Tenés que aceptar los términos y la política de privacidad.")
          @AssertTrue(message = "Tenés que aceptar los términos y la política de privacidad.")
          Boolean acceptTerms) {}

  public record TokenRequest(@NotBlank String token) {}

  public record EmailRequest(@NotBlank @Email String email) {}

  public record ResetPasswordRequest(
      @NotBlank String token,
      @NotBlank
          @Size(min = 8, max = 72, message = "La contraseña debe tener entre 8 y 72 caracteres.")
          String password) {}

  public record LoginRequest(
      @NotBlank(message = "El correo es obligatorio.") @Size(max = 254) String email,
      @NotBlank(message = "La contraseña es obligatoria.") @Size(max = 200) String password) {}

  public record ChangePasswordRequest(
      @NotBlank(message = "Escribí tu contraseña actual.") @Size(max = 200) String currentPassword,
      @NotBlank
          @Size(min = 8, max = 72, message = "La contraseña debe tener entre 8 y 72 caracteres.")
          String newPassword) {}

  public record SessionResponse(String accessToken, Instant expiresAt, UserResponse user) {}

  public record UserResponse(
      UUID id,
      String email,
      String fullName,
      String phone,
      String role,
      UUID businessId,
      boolean emailVerified,
      /** Dueño que todavía no aceptó la versión vigente de los Términos para establecimientos. */
      boolean pendingBusinessTerms) {

    public static UserResponse of(User user, UUID businessId) {
      return new UserResponse(
          user.getId(),
          user.getEmail(),
          user.getFullName(),
          user.getPhone(),
          user.getRole().name(),
          businessId,
          user.isEmailVerified(),
          user.getRole() == Role.BUSINESS_OWNER
              && !LegalVersions.BUSINESS_TERMS.equals(user.getBusinessTermsVersion()));
    }
  }

  @PostMapping("/register")
  @ResponseStatus(HttpStatus.CREATED)
  public SessionResponse register(
      @Valid @RequestBody RegisterRequest request, HttpServletRequest http) {
    if (honeytokens.isDecoyEmail(request.email())) {
      // Quien registra el correo señuelo lo sacó del .env falso: parece que ya existe.
      monitor.report(http, ThreatKind.HONEYTOKEN, null, "Registro con el correo señuelo");
      throw ApiException.conflict("EMAIL_TAKEN", "Ya existe una cuenta con ese correo.");
    }
    var session =
        auth.register(request.email(), request.password(), request.fullName(), request.phone());
    return toResponse(session);
  }

  @PostMapping("/login")
  public SessionResponse login(@Valid @RequestBody LoginRequest request, HttpServletRequest http) {
    if (honeytokens.isDecoyEmail(request.email())
        || honeytokens.containsDecoySecret(request.password())) {
      // Misma respuesta que una clave incorrecta: que no sepa que cayó en la trampa.
      monitor.report(http, ThreatKind.HONEYTOKEN, null, "Acceso con la credencial señuelo");
      throw AuthService.badCredentials();
    }
    try {
      return toResponse(auth.login(request.email(), request.password()));
    } catch (ApiException e) {
      if ("ACCOUNT_LOCKED".equals(e.code())) {
        monitor.report(http, ThreatKind.ACCOUNT_LOCKED, null, null);
      } else if ("BAD_CREDENTIALS".equals(e.code())) {
        monitor.report(http, ThreatKind.LOGIN_FAILED, null, null);
      }
      throw e;
    }
  }

  /** Cambia la contraseña con la actual; cierra las demás sesiones y devuelve una nueva. */
  @PostMapping("/change-password")
  public SessionResponse changePassword(
      @AuthenticationPrincipal Jwt jwt,
      @Valid @RequestBody ChangePasswordRequest request,
      HttpServletRequest http) {
    try {
      User user =
          accounts.changePassword(
              CurrentUser.id(jwt), request.currentPassword(), request.newPassword());
      return toResponse(auth.sessionFor(user));
    } catch (ApiException e) {
      if ("BAD_CREDENTIALS".equals(e.code())) {
        monitor.report(http, ThreatKind.LOGIN_FAILED, CurrentUser.id(jwt), "Cambio de clave");
      }
      throw e;
    }
  }

  /** Cierra la sesión en todos los dispositivos (incluido este). */
  @PostMapping("/logout-all")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void logoutAll(@AuthenticationPrincipal Jwt jwt) {
    accounts.revokeSessions(CurrentUser.id(jwt));
  }

  /** Confirma el correo con el token del enlace. */
  @PostMapping("/verify-email")
  public UserResponse verifyEmail(@Valid @RequestBody TokenRequest request) {
    User user = accounts.verifyEmail(request.token());
    return UserResponse.of(user, businessIdOf(user));
  }

  @PostMapping("/resend-verification")
  @ResponseStatus(HttpStatus.ACCEPTED)
  public void resendVerification(@AuthenticationPrincipal Jwt jwt) {
    accounts.resendVerification(CurrentUser.id(jwt));
  }

  /** Siempre 202: no revela si el correo tiene cuenta. */
  @PostMapping("/forgot-password")
  @ResponseStatus(HttpStatus.ACCEPTED)
  public void forgotPassword(@Valid @RequestBody EmailRequest request, HttpServletRequest http) {
    if (honeytokens.isDecoyEmail(request.email())) {
      monitor.report(http, ThreatKind.HONEYTOKEN, null, "Recuperación con el correo señuelo");
      return;
    }
    accounts.requestPasswordReset(request.email());
  }

  /** Cambia la contraseña y deja la sesión iniciada. */
  @PostMapping("/reset-password")
  public SessionResponse resetPassword(@Valid @RequestBody ResetPasswordRequest request) {
    User user = accounts.resetPassword(request.token(), request.password());
    return toResponse(auth.sessionFor(user));
  }

  private UUID businessIdOf(User user) {
    return businesses
        .findFirstByOwnerIdAndDeletedAtIsNullOrderByCreatedAtAsc(user.getId())
        .map(b -> b.getId())
        .orElse(null);
  }

  private SessionResponse toResponse(AuthService.Session session) {
    User user = session.user();
    UUID businessId =
        businesses
            .findFirstByOwnerIdAndDeletedAtIsNullOrderByCreatedAtAsc(user.getId())
            .map(b -> b.getId())
            .orElse(null);
    return new SessionResponse(
        session.token().value(), session.token().expiresAt(), UserResponse.of(user, businessId));
  }
}
