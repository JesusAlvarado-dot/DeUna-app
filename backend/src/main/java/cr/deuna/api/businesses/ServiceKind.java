package cr.deuna.api.businesses;

/**
 * Tipo de servicio común entre negocios de una misma categoría. Cada negocio nombra sus servicios
 * como quiere ("Corte clásico", "Mani tradicional"…), pero el tipo permite comparar entre todos,
 * por ejemplo para "De una": el primer espacio libre cerca para ese tipo de servicio.
 *
 * <p>Cada tipo pertenece a una categoría ({@link #categorySlug()}); {@link #OTRO} sirve para
 * cualquiera. Al agregar un tipo, sumarlo también al CHECK de {@code services.kind} con una
 * migración y a {@code ServiceKind} de la app.
 */
public enum ServiceKind {
  // Barberías
  CORTE("barberia"),
  FADE("barberia"),
  CORTE_BARBA("barberia"),
  BARBA("barberia"),
  NINO("barberia"),
  // Uñas
  MANICURA("unas"),
  SEMIPERMANENTE("unas"),
  ACRILICAS("unas"),
  PEDICURA("unas"),
  MANI_PEDI("unas"),
  // Cualquier categoría
  OTRO(null);

  private final String categorySlug;

  ServiceKind(String categorySlug) {
    this.categorySlug = categorySlug;
  }

  /** Categoría a la que pertenece; {@code null} si sirve para cualquiera. */
  public String categorySlug() {
    return categorySlug;
  }

  /** ¿Puede usarlo un negocio de esa categoría? */
  public boolean fits(String businessCategory) {
    return categorySlug == null || categorySlug.equals(businessCategory);
  }
}
