package cr.deuna.api.legal;

import cr.deuna.api.config.DeunaProperties;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Component;

/**
 * Avisa al arrancar si faltan los datos del titular (razón social, cédula, domicilio).
 *
 * <p>La normativa de comercio electrónico (Decreto 37899-MEIC) pide identificar al proveedor; la
 * Ley 8968 pide identificar al responsable de la base de datos. La app muestra "pendiente" mientras
 * falten, nunca datos inventados.
 */
@Component
class LegalHolderCheck {

  private static final Logger log = LoggerFactory.getLogger(LegalHolderCheck.class);

  private final DeunaProperties properties;

  LegalHolderCheck(DeunaProperties properties) {
    this.properties = properties;
  }

  @EventListener(ApplicationReadyEvent.class)
  void warnIfIncomplete() {
    if (!properties.legal().isComplete()) {
      log.warn(
          "Faltan datos del titular legal (DEUNA_LEGAL_HOLDER_NAME, DEUNA_LEGAL_HOLDER_ID, "
              + "DEUNA_LEGAL_ADDRESS). Completalos antes de abrir DEUNA al público.");
    }
  }
}
