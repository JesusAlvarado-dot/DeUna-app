package cr.deuna.api.defense;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Locale;
import java.util.regex.Pattern;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * Trampas.
 *
 * <ul>
 *   <li><b>Rutas trampa</b>: lo que buscan los escáneres y nadie legítimo pide (/.env, /.git,
 *       /wp-admin, /phpmyadmin, /actuator/env, /api/v1/internal…). Caddy las manda a la API. Un
 *       solo pedido bloquea la IP. {@code /.env} devuelve un archivo falso con credenciales
 *       señuelo ({@link Honeytokens}); el resto, un 404 igual al de cualquier ruta inexistente,
 *       para que no se note la trampa.
 *   <li><b>Secretos señuelo</b>: si una solicitud trae la llave o la clave del .env falso.
 *   <li><b>Sondeos</b>: patrones de inyección (SQL, XSS, Log4Shell, recorrido de rutas) y
 *       herramientas de ataque conocidas en la URL o en las cabeceras. No se cortan (las consultas
 *       son parametrizadas y no les sirven) pero suman puntos a la IP.
 * </ul>
 */
@Component
@Order(Ordered.HIGHEST_PRECEDENCE + 6)
public class TrapFilter extends OncePerRequestFilter {

  /** Rutas (en minúscula) cuyo prefijo delata a un atacante. */
  static final List<String> BAIT_PREFIXES =
      List.of(
          "/.env",
          "/api/.env",
          "/.git",
          "/.svn",
          "/.aws",
          "/.ssh",
          "/.docker",
          "/.vscode",
          "/.htaccess",
          "/.htpasswd",
          "/.ds_store",
          "/wp-admin",
          "/wp-login",
          "/wp-content",
          "/wp-includes",
          "/wp-config",
          "/xmlrpc.php",
          "/phpmyadmin",
          "/pma",
          "/myadmin",
          "/adminer",
          "/admin.php",
          "/config.php",
          "/phpinfo",
          "/info.php",
          "/server-status",
          "/cgi-bin",
          "/vendor/phpunit",
          "/backup",
          "/respaldos",
          "/dump.sql",
          "/db.sql",
          "/database.sql",
          "/h2-console",
          "/console",
          "/solr",
          "/boaform",
          "/hnap1",
          "/actuator/env",
          "/actuator/heapdump",
          "/actuator/configprops",
          "/actuator/mappings",
          "/actuator/loggers",
          "/actuator/threaddump",
          "/actuator/beans",
          "/actuator/shutdown",
          "/api/v1/internal",
          "/api/v1/debug",
          "/api/internal");

  private static final List<Pattern> PROBES =
      List.of(
          Pattern.compile("\\$\\{\\s*(jndi|env|sys|lower|upper|::)", Pattern.CASE_INSENSITIVE),
          Pattern.compile("union(\\s|/\\*.*?\\*/|\\+)+(all(\\s|\\+)+)?select", Pattern.CASE_INSENSITIVE),
          Pattern.compile("'\\s*or\\s+'?\\d+'?\\s*=\\s*'?\\d+", Pattern.CASE_INSENSITIVE),
          Pattern.compile("(pg_sleep|waitfor\\s+delay|benchmark)\\s*\\(", Pattern.CASE_INSENSITIVE),
          Pattern.compile(";\\s*(drop|truncate|alter)\\s+table", Pattern.CASE_INSENSITIVE),
          Pattern.compile("<\\s*script|javascript:|onerror\\s*=", Pattern.CASE_INSENSITIVE),
          Pattern.compile("\\.\\./|\\.\\.\\\\|/etc/passwd|win\\.ini", Pattern.CASE_INSENSITIVE));

  private static final Pattern ATTACK_TOOLS =
      Pattern.compile(
          "sqlmap|nikto|nmap|masscan|zgrab|nuclei|wpscan|acunetix|gobuster|dirbuster|ffuf|hydra"
              + "|feroxbuster|whatweb|openvas|nessus|jaeles",
          Pattern.CASE_INSENSITIVE);

  private final ThreatMonitor monitor;
  private final Honeytokens honeytokens;

  public TrapFilter(ThreatMonitor monitor, Honeytokens honeytokens) {
    this.monitor = monitor;
    this.honeytokens = honeytokens;
  }

  @Override
  protected void doFilterInternal(
      HttpServletRequest request, HttpServletResponse response, FilterChain chain)
      throws ServletException, IOException {
    if (!monitor.enabled()) {
      chain.doFilter(request, response);
      return;
    }
    String path = request.getRequestURI().toLowerCase(Locale.ROOT);
    if (isBait(path)) {
      monitor.report(request, ThreatKind.HONEYPOT, null, "Agente: " + agent(request));
      if (path.startsWith("/.env") || path.startsWith("/api/.env")) {
        response.setStatus(HttpServletResponse.SC_OK);
        response.setContentType("text/plain;charset=UTF-8");
        response.getWriter().write(honeytokens.fakeEnv());
      } else {
        notFound(response);
      }
      return;
    }
    if (carriesDecoySecret(request)) {
      monitor.report(request, ThreatKind.HONEYTOKEN, null, "Usó la llave señuelo del .env falso");
      response.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
      return;
    }
    String probe = probe(request);
    if (probe != null) {
      monitor.report(request, ThreatKind.INJECTION_PROBE, null, probe);
    }
    chain.doFilter(request, response);
  }

  static boolean isBait(String lowerPath) {
    return BAIT_PREFIXES.stream().anyMatch(lowerPath::startsWith);
  }

  private boolean carriesDecoySecret(HttpServletRequest request) {
    return honeytokens.containsDecoySecret(request.getHeader("Authorization"))
        || honeytokens.containsDecoySecret(request.getHeader("X-Api-Key"));
  }

  /** Devuelve una descripción del sondeo, o null si la solicitud parece normal. */
  static String probe(HttpServletRequest request) {
    String agent = request.getHeader("User-Agent");
    if (agent != null && ATTACK_TOOLS.matcher(agent).find()) {
      return "Herramienta de ataque: " + ThreatMonitor.truncate(agent, 120);
    }
    for (String value :
        new String[] {
          decode(request.getQueryString()),
          decode(request.getRequestURI()),
          agent,
          request.getHeader("Referer")
        }) {
      if (value == null) {
        continue;
      }
      for (Pattern pattern : PROBES) {
        var matcher = pattern.matcher(value);
        if (matcher.find()) {
          return "Patrón sospechoso: " + ThreatMonitor.truncate(matcher.group(), 60);
        }
      }
    }
    return null;
  }

  private static String decode(String value) {
    if (value == null) {
      return null;
    }
    try {
      // Dos pasadas: los escáneres suelen codificar dos veces (%252e%252e%252f).
      String once = URLDecoder.decode(value, StandardCharsets.UTF_8);
      return URLDecoder.decode(once, StandardCharsets.UTF_8);
    } catch (IllegalArgumentException e) {
      return value;
    }
  }

  private static String agent(HttpServletRequest request) {
    String agent = request.getHeader("User-Agent");
    return agent == null ? "(sin agente)" : ThreatMonitor.truncate(agent, 200);
  }

  private static void notFound(HttpServletResponse response) throws IOException {
    response.setStatus(HttpServletResponse.SC_NOT_FOUND);
    response.setContentType("application/problem+json;charset=UTF-8");
    response
        .getWriter()
        .write("{\"detail\":\"Ruta no encontrada.\",\"status\":404,\"code\":\"NOT_FOUND\"}");
  }
}
