package cr.deuna.api.users;

import cr.deuna.api.auth.AccountService;
import cr.deuna.api.auth.AuthController.UserResponse;
import cr.deuna.api.businesses.BusinessRepository;
import cr.deuna.api.legal.LegalVersions;
import cr.deuna.api.shared.ApiException;
import cr.deuna.api.shared.CurrentUser;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.Clock;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/me")
@SecurityRequirement(name = "bearer")
public class MeController {

  private final UserRepository users;
  private final BusinessRepository businesses;
  private final AccountService accounts;
  private final Clock clock;

  public MeController(
      UserRepository users,
      BusinessRepository businesses,
      AccountService accounts,
      Clock clock) {
    this.users = users;
    this.businesses = businesses;
    this.accounts = accounts;
    this.clock = clock;
  }

  public record DeleteAccountRequest(@NotBlank(message = "Escribí tu contraseña.") String password) {}

  /** Elimina la cuenta (pide la contraseña). Ver {@link AccountService#deleteAccount}. */
  @DeleteMapping
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void delete(
      @AuthenticationPrincipal Jwt jwt, @Valid @RequestBody DeleteAccountRequest request) {
    accounts.deleteAccount(CurrentUser.id(jwt), request.password());
  }

  public record UpdateProfileRequest(
      @NotBlank(message = "El nombre es obligatorio.") @Size(max = 120) String fullName,
      @Size(max = 30)
          @Pattern(regexp = "^[0-9 +()-]*$", message = "El teléfono solo puede tener números.")
          String phone) {}

  @GetMapping
  @Transactional(readOnly = true)
  public UserResponse me(@AuthenticationPrincipal Jwt jwt) {
    return toResponse(requireUser(CurrentUser.id(jwt)));
  }

  @PutMapping
  @Transactional
  public UserResponse update(
      @AuthenticationPrincipal Jwt jwt, @Valid @RequestBody UpdateProfileRequest request) {
    User user = requireUser(CurrentUser.id(jwt));
    user.updateProfile(request.fullName(), request.phone());
    return toResponse(user);
  }

  /** El dueño acepta la versión vigente de los Términos para establecimientos. */
  @PostMapping("/business-terms")
  @Transactional
  public UserResponse acceptBusinessTerms(@AuthenticationPrincipal Jwt jwt) {
    User user = requireUser(CurrentUser.id(jwt));
    if (user.getRole() != Role.BUSINESS_OWNER) {
      throw ApiException.forbidden();
    }
    user.acceptBusinessTerms(clock.instant(), LegalVersions.BUSINESS_TERMS);
    return toResponse(user);
  }

  private User requireUser(UUID id) {
    return users.findById(id).filter(u -> !u.isDeleted()).orElseThrow(() -> ApiException.notFound("El usuario"));
  }

  private UserResponse toResponse(User user) {
    UUID businessId =
        businesses
            .findFirstByOwnerIdAndDeletedAtIsNullOrderByCreatedAtAsc(user.getId())
            .map(b -> b.getId())
            .orElse(null);
    return UserResponse.of(user, businessId);
  }
}
