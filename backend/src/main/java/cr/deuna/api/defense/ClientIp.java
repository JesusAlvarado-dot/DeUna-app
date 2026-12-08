package cr.deuna.api.defense;

import jakarta.servlet.http.HttpServletRequest;

/**
 * IP del cliente.
 *
 * <p>En producción la API solo es alcanzable por Caddy (sin puerto publicado). Caddy ignora el
 * {@code X-Forwarded-For} que mande el cliente y pone la IP real, y Spring lo aplica con {@code
 * server.forward-headers-strategy=framework}; por eso {@code getRemoteAddr()} es confiable. Si la
 * API quedara expuesta directo a internet, cualquiera podría inventarse la IP con esa cabecera.
 */
public final class ClientIp {

  private ClientIp() {}

  public static String of(HttpServletRequest request) {
    String ip = request.getRemoteAddr();
    if (ip == null || ip.isBlank()) {
      return "desconocida";
    }
    return ip.length() > 64 ? ip.substring(0, 64) : ip;
  }
}
