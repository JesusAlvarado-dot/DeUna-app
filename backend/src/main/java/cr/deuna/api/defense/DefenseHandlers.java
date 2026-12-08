package cr.deuna.api.defense;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.util.Locale;
import java.util.UUID;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.core.AuthenticationException;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.server.resource.InvalidBearerTokenException;
import org.springframework.security.oauth2.server.resource.web.BearerTokenAuthenticationEntryPoint;
import org.springframework.security.oauth2.server.resource.web.access.BearerTokenAccessDeniedHandler;
import org.springframework.security.web.AuthenticationEntryPoint;
import org.springframework.security.web.access.AccessDeniedHandler;
import org.springframework.stereotype.Component;

/**
 * Respuestas 401/403 de Spring Security que además avisan al {@link ThreatMonitor}.
 *
 * <ul>
 *   <li>401 con un token de firma inválida, algoritmo cambiado o mal formado → token manipulado.
 *       Uno vencido o de una sesión cerrada es normal y no suma puntos.
 *   <li>403 por rol (un cliente pidiendo /api/v1/admin) → intento de escalar privilegios.
 * </ul>
 */
@Component
public class DefenseHandlers {

  private final ThreatMonitor monitor;
  private final BearerTokenAuthenticationEntryPoint entryPoint =
      new BearerTokenAuthenticationEntryPoint();
  private final BearerTokenAccessDeniedHandler accessDenied = new BearerTokenAccessDeniedHandler();

  public DefenseHandlers(ThreatMonitor monitor) {
    this.monitor = monitor;
  }

  public AuthenticationEntryPoint authenticationEntryPoint() {
    return this::commence;
  }

  public AccessDeniedHandler accessDeniedHandler() {
    return this::denied;
  }

  private void commence(
      HttpServletRequest request, HttpServletResponse response, AuthenticationException ex)
      throws IOException {
    if (ex instanceof InvalidBearerTokenException) {
      String message = String.valueOf(ex.getMessage());
      if (message.contains(SessionValidator.REVOKED)) {
        monitor.report(request, ThreatKind.SESSION_REVOKED, null, null);
      } else if (!message.toLowerCase(Locale.ROOT).contains("expired")) {
        monitor.report(
            request, ThreatKind.TAMPERED_TOKEN, null, ThreatMonitor.truncate(message, 200));
      }
    }
    entryPoint.commence(request, response, ex);
  }

  private void denied(
      HttpServletRequest request, HttpServletResponse response, AccessDeniedException ex)
      throws IOException {
    monitor.report(request, ThreatKind.PRIVILEGE_ESCALATION, currentUserId(), null);
    accessDenied.handle(request, response, ex);
  }

  static UUID currentUserId() {
    var auth = SecurityContextHolder.getContext().getAuthentication();
    if (auth == null) {
      return null;
    }
    try {
      return UUID.fromString(auth.getName());
    } catch (RuntimeException e) {
      return null;
    }
  }
}
