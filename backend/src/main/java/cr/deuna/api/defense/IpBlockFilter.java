package cr.deuna.api.defense;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.time.Clock;
import java.time.Duration;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * Primera barrera: una IP bloqueada no llega a nada más (ni al login ni a las trampas).
 *
 * <p>Corre después del filtro de cabeceras reenviadas de Spring (para ver la IP real que puso
 * Caddy) y antes de todo lo demás.
 */
@Component
@Order(Ordered.HIGHEST_PRECEDENCE + 5)
public class IpBlockFilter extends OncePerRequestFilter {

  private final ThreatMonitor monitor;
  private final Clock clock;

  public IpBlockFilter(ThreatMonitor monitor, Clock clock) {
    this.monitor = monitor;
    this.clock = clock;
  }

  @Override
  protected void doFilterInternal(
      HttpServletRequest request, HttpServletResponse response, FilterChain chain)
      throws ServletException, IOException {
    String ip = ClientIp.of(request);
    var until = monitor.enabled() && !monitor.isTrusted(ip) ? monitor.blockedUntil(ip) : null;
    if (until == null) {
      chain.doFilter(request, response);
      return;
    }
    long seconds = Math.max(1, Duration.between(clock.instant(), until).toSeconds());
    response.setStatus(HttpServletResponse.SC_FORBIDDEN);
    response.setHeader("Retry-After", Long.toString(seconds));
    response.setContentType("application/problem+json;charset=UTF-8");
    response
        .getWriter()
        .write(
            "{\"status\":403,\"code\":\"ACCESS_BLOCKED\",\"detail\":\"Bloqueamos por un tiempo"
                + " las solicitudes desde tu conexión por actividad sospechosa. Si creés que es un"
                + " error, escribinos.\"}");
  }
}
