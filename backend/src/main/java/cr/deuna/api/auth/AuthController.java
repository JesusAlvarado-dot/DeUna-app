package cr.deuna.api.auth;

import cr.deuna.api.businesses.BusinessRepository;
import cr.deuna.api.users.User;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {

  private final AuthService auth;
  private final BusinessRepository businesses;

  public AuthController(AuthService auth, BusinessRepository businesses) {
    this.auth = auth;
    this.businesses = businesses;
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
          String phone) {}

  public record LoginRequest(
      @NotBlank(message = "El correo es obligatorio.") String email,
      @NotBlank(message = "La contraseña es obligatoria.") String password) {}

  public record SessionResponse(String accessToken, Instant expiresAt, UserResponse user) {}

  public record UserResponse(
      UUID id, String email, String fullName, String phone, String role, UUID businessId) {

    public static UserResponse of(User user, UUID businessId) {
      return new UserResponse(
          user.getId(),
          user.getEmail(),
          user.getFullName(),
          user.getPhone(),
          user.getRole().name(),
          businessId);
    }
  }

  @PostMapping("/register")
  @ResponseStatus(HttpStatus.CREATED)
  public SessionResponse register(@Valid @RequestBody RegisterRequest request) {
    var session =
        auth.register(request.email(), request.password(), request.fullName(), request.phone());
    return toResponse(session);
  }

  @PostMapping("/login")
  public SessionResponse login(@Valid @RequestBody LoginRequest request) {
    return toResponse(auth.login(request.email(), request.password()));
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
