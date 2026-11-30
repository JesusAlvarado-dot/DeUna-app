package cr.deuna.api.businesses;

/**
 * Tipo de servicio común entre negocios. Cada barbería nombra sus servicios como quiere
 * ("Corte clásico", "Corte tradicional"…), pero el tipo permite comparar entre todas, por ejemplo
 * para "De una": el primer corte libre cerca.
 */
public enum ServiceKind {
  CORTE,
  FADE,
  CORTE_BARBA,
  BARBA,
  NINO,
  OTRO
}
