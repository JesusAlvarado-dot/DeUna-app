package cr.deuna.api.shared;

import java.sql.SQLException;
import java.util.LinkedHashMap;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ProblemDetail;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.MissingServletRequestParameterException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import org.springframework.web.servlet.resource.NoResourceFoundException;

/** Traduce errores a Problem Details (RFC 9457) con un {@code code} propio. */
@RestControllerAdvice
public class GlobalExceptionHandler {

  private static final Logger log = LoggerFactory.getLogger(GlobalExceptionHandler.class);

  /** SQLSTATE de PostgreSQL para violación de una restricción de exclusión. */
  private static final String EXCLUSION_VIOLATION = "23P01";

  @ExceptionHandler(ApiException.class)
  ResponseEntity<ProblemDetail> handleApi(ApiException ex) {
    return problem(ex.status(), ex.code(), ex.getMessage());
  }

  @ExceptionHandler(MethodArgumentNotValidException.class)
  ResponseEntity<ProblemDetail> handleValidation(MethodArgumentNotValidException ex) {
    Map<String, String> fields = new LinkedHashMap<>();
    ex.getBindingResult()
        .getFieldErrors()
        .forEach(e -> fields.putIfAbsent(e.getField(), e.getDefaultMessage()));
    var response = problem(HttpStatus.BAD_REQUEST, "VALIDATION", "Revisá los datos enviados.");
    response.getBody().setProperty("fields", fields);
    return response;
  }

  @ExceptionHandler({
    HttpMessageNotReadableException.class,
    MethodArgumentTypeMismatchException.class,
    MissingServletRequestParameterException.class
  })
  ResponseEntity<ProblemDetail> handleBadInput(Exception ex) {
    return problem(HttpStatus.BAD_REQUEST, "BAD_REQUEST", "La solicitud no tiene el formato esperado.");
  }

  @ExceptionHandler(DataIntegrityViolationException.class)
  ResponseEntity<ProblemDetail> handleIntegrity(DataIntegrityViolationException ex) {
    if (EXCLUSION_VIOLATION.equals(sqlState(ex))) {
      return problem(
          HttpStatus.CONFLICT, "SLOT_TAKEN", "Ese espacio acaba de ser tomado. Elegí otro horario.");
    }
    log.warn("Violación de integridad: {}", ex.getMostSpecificCause().getMessage());
    return problem(HttpStatus.CONFLICT, "CONFLICT", "La operación choca con datos existentes.");
  }

  @ExceptionHandler(AccessDeniedException.class)
  ResponseEntity<ProblemDetail> handleAccessDenied(AccessDeniedException ex) {
    return problem(HttpStatus.FORBIDDEN, "FORBIDDEN", "No tenés permiso para esta acción.");
  }

  @ExceptionHandler(NoResourceFoundException.class)
  ResponseEntity<ProblemDetail> handleNoResource(NoResourceFoundException ex) {
    return problem(HttpStatus.NOT_FOUND, "NOT_FOUND", "Ruta no encontrada.");
  }

  @ExceptionHandler(Exception.class)
  ResponseEntity<ProblemDetail> handleUnexpected(Exception ex) {
    log.error("Error no controlado", ex);
    return problem(
        HttpStatus.INTERNAL_SERVER_ERROR, "INTERNAL", "Ocurrió un error inesperado. Intentá de nuevo.");
  }

  private static ResponseEntity<ProblemDetail> problem(HttpStatus status, String code, String detail) {
    var body = ProblemDetail.forStatusAndDetail(status, detail);
    body.setProperty("code", code);
    return ResponseEntity.status(status).body(body);
  }

  private static String sqlState(Throwable ex) {
    for (Throwable t = ex; t != null; t = t.getCause()) {
      if (t instanceof SQLException sql && sql.getSQLState() != null) {
        return sql.getSQLState();
      }
    }
    return null;
  }
}
