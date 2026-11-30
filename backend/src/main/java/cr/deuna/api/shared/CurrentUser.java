package cr.deuna.api.shared;

import java.util.UUID;
import org.springframework.security.oauth2.jwt.Jwt;

/** Extrae el id del usuario autenticado (el {@code sub} del JWT). */
public final class CurrentUser {

  private CurrentUser() {}

  public static UUID id(Jwt jwt) {
    if (jwt == null) {
      throw new ApiException(
          org.springframework.http.HttpStatus.UNAUTHORIZED, "UNAUTHORIZED", "Iniciá sesión.");
    }
    return UUID.fromString(jwt.getSubject());
  }
}
