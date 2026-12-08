package cr.deuna.api.defense;

import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.core.OAuth2Error;
import org.springframework.security.oauth2.core.OAuth2TokenValidator;
import org.springframework.security.oauth2.core.OAuth2TokenValidatorResult;
import org.springframework.security.oauth2.jwt.Jwt;

/**
 * Hace revocables los JWT: además de la firma y el vencimiento, el token tiene que coincidir con
 * el estado actual del usuario.
 *
 * <ul>
 *   <li>La versión de sesión ({@code sv}) es la de la base: cambiar o restablecer la contraseña,
 *       "cerrar sesión en todos lados" o eliminar la cuenta la suben y matan los tokens viejos.
 *   <li>El rol del token es el rol actual: si cambia, hay que volver a entrar.
 *   <li>La cuenta existe y no fue eliminada.
 * </ul>
 *
 * <p>Cuesta una consulta por clave primaria por solicitud autenticada.
 */
public class SessionValidator implements OAuth2TokenValidator<Jwt> {

  /** Descripción del error: el punto de entrada la usa para no confundirlo con un token falso. */
  public static final String REVOKED = "session_revoked";

  private static final OAuth2TokenValidatorResult FAILURE =
      OAuth2TokenValidatorResult.failure(new OAuth2Error("invalid_token", REVOKED, null));

  private record State(int sessionVersion, String role, boolean deleted) {}

  private final JdbcClient jdbc;

  public SessionValidator(JdbcClient jdbc) {
    this.jdbc = jdbc;
  }

  @Override
  public OAuth2TokenValidatorResult validate(Jwt jwt) {
    UUID userId;
    try {
      userId = UUID.fromString(jwt.getSubject());
    } catch (RuntimeException e) {
      return FAILURE;
    }
    Object sv = jwt.getClaims().get("sv");
    if (!(sv instanceof Number version)) {
      return FAILURE;
    }
    var state =
        jdbc.sql("SELECT session_version, role, deleted_at IS NOT NULL FROM users WHERE id = :id")
            .param("id", userId)
            .query((rs, i) -> new State(rs.getInt(1), rs.getString(2), rs.getBoolean(3)))
            .optional();
    if (state.isEmpty() || state.get().deleted()) {
      return FAILURE;
    }
    List<String> roles = jwt.getClaimAsStringList("roles");
    if (state.get().sessionVersion() != version.intValue()
        || roles == null
        || !roles.equals(List.of(state.get().role()))) {
      return FAILURE;
    }
    return OAuth2TokenValidatorResult.success();
  }
}
