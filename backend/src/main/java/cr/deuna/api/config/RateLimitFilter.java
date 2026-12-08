package cr.deuna.api.config;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import cr.deuna.api.defense.ThreatKind;
import cr.deuna.api.defense.ThreatMonitor;
import java.io.IOException;
import java.time.Clock;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicInteger;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * Límite de intentos por IP en las rutas sensibles (acceso, registro, recuperación de clave):
 * frena la adivinación de contraseñas y el envío masivo de correos.
 *
 * <p>Ventana fija en memoria: suficiente para una sola instancia en el VPS. Con varias
 * instancias habría que moverlo a Redis o al proxy.
 */
@Component
@Order(Ordered.HIGHEST_PRECEDENCE + 10)
public class RateLimitFilter extends OncePerRequestFilter {

  private static final Logger log = LoggerFactory.getLogger(RateLimitFilter.class);

  private static final Set<String> LIMITED =
      Set.of(
          "/api/v1/auth/login",
          "/api/v1/auth/register",
          "/api/v1/auth/forgot-password",
          "/api/v1/auth/reset-password",
          "/api/v1/auth/verify-email",
          "/api/v1/auth/resend-verification");

  private record Window(long startsAtSecond, AtomicInteger count) {}

  private final Map<String, Window> windows = new ConcurrentHashMap<>();
  private final int limit;
  private final long windowSeconds;
  private final Clock clock;
  private final ThreatMonitor monitor;

  public RateLimitFilter(DeunaProperties properties, Clock clock, ThreatMonitor monitor) {
    this.limit = properties.rateLimit().authRequests();
    this.windowSeconds = properties.rateLimit().windowSeconds();
    this.clock = clock;
    this.monitor = monitor;
  }

  @Override
  protected boolean shouldNotFilter(HttpServletRequest request) {
    return !"POST".equals(request.getMethod()) || !LIMITED.contains(request.getRequestURI());
  }

  @Override
  protected void doFilterInternal(
      HttpServletRequest request, HttpServletResponse response, FilterChain chain)
      throws ServletException, IOException {
    long now = clock.instant().getEpochSecond();
    String key = request.getRemoteAddr() + "|" + request.getRequestURI();
    Window window =
        windows.compute(
            key,
            (k, current) ->
                current == null || now - current.startsAtSecond() >= windowSeconds
                    ? new Window(now, new AtomicInteger())
                    : current);
    if (window.count().incrementAndGet() > limit) {
      long retryAfter = Math.max(1, windowSeconds - (now - window.startsAtSecond()));
      log.warn("Límite de intentos alcanzado en {} desde una IP", request.getRequestURI());
      monitor.report(request, ThreatKind.RATE_LIMITED, null, null);
      response.setStatus(429);
      response.setHeader("Retry-After", Long.toString(retryAfter));
      response.setContentType("application/problem+json;charset=UTF-8");
      response
          .getWriter()
          .write(
              "{\"status\":429,\"code\":\"RATE_LIMITED\",\"detail\":\"Demasiados intentos."
                  + " Esperá unos minutos e intentá de nuevo.\"}");
      return;
    }
    chain.doFilter(request, response);
  }

  /** Limpia ventanas vencidas para que el mapa no crezca sin fin. */
  @Scheduled(fixedDelayString = "PT5M")
  void evictExpired() {
    long now = clock.instant().getEpochSecond();
    windows.values().removeIf(w -> now - w.startsAtSecond() >= windowSeconds);
  }
}
