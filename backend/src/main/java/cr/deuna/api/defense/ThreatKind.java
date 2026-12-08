package cr.deuna.api.defense;

/**
 * Tipos de evento de seguridad, con su gravedad y los puntos de sospecha que suman a la IP.
 *
 * <p>Una IP que junta {@code deuna.defense.ban-threshold} puntos (100) dentro de la ventana queda
 * bloqueada. Las trampas valen 100: nadie legítimo cae en ellas, así que bloquean de una vez.
 * Los errores que una persona normal puede cometer (una clave mal escrita) valen poco.
 */
public enum ThreatKind {
  /** Pidió una ruta trampa (/.env, /wp-admin, /.git, /api/v1/internal…). */
  HONEYPOT(Severity.CRITICAL, 100, "Ruta trampa"),
  /** Usó una credencial señuelo (las del .env falso). */
  HONEYTOKEN(Severity.CRITICAL, 100, "Credencial señuelo"),
  /** Token con firma inválida, algoritmo cambiado o mal formado: alguien lo manipuló. */
  TAMPERED_TOKEN(Severity.HIGH, 25, "Token manipulado"),
  /** Usuario autenticado intentando una ruta de otro rol (cliente en /admin). */
  PRIVILEGE_ESCALATION(Severity.HIGH, 25, "Intento de escalar privilegios"),
  /** Patrones de inyección o de explotación en la URL o en las cabeceras. */
  INJECTION_PROBE(Severity.HIGH, 25, "Sondeo de inyección"),
  /** Un servicio negó el acceso a un recurso ajeno (reserva o negocio de otra persona). */
  FORBIDDEN_RESOURCE(Severity.MEDIUM, 10, "Acceso a recurso ajeno"),
  /** Superó el límite de intentos por IP. */
  RATE_LIMITED(Severity.MEDIUM, 10, "Límite de intentos"),
  /** Un correo quedó bloqueado por demasiadas claves incorrectas. */
  ACCOUNT_LOCKED(Severity.MEDIUM, 10, "Cuenta bloqueada por intentos"),
  /** Contraseña incorrecta. */
  LOGIN_FAILED(Severity.LOW, 3, "Acceso fallido"),
  /** Ruta inexistente de la API: suele ser un escaneo. */
  SCANNING(Severity.LOW, 2, "Ruta inexistente"),
  /** Token válido de una sesión ya cerrada (cambio de clave, cuenta eliminada…). */
  SESSION_REVOKED(Severity.LOW, 0, "Sesión revocada"),
  /** Se bloqueó una IP (lo registra el propio monitor). */
  IP_BLOCKED(Severity.HIGH, 0, "IP bloqueada");

  public enum Severity {
    LOW,
    MEDIUM,
    HIGH,
    CRITICAL
  }

  private final Severity severity;
  private final int points;
  private final String label;

  ThreatKind(Severity severity, int points, String label) {
    this.severity = severity;
    this.points = points;
    this.label = label;
  }

  public Severity severity() {
    return severity;
  }

  public int points() {
    return points;
  }

  public String label() {
    return label;
  }
}
