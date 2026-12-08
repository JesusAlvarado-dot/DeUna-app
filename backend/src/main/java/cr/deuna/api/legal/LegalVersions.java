package cr.deuna.api.legal;

/**
 * Versión vigente de cada texto legal (la fecha de su última actualización).
 *
 * <p>Los textos viven en la app ({@code frontend/lib/features/legal/legal_texts.dart}); al
 * cambiarlos hay que subir aquí la versión y la fecha que muestra la app. Se guarda qué versión
 * aceptó cada persona como constancia del consentimiento (Ley 8968).
 */
public final class LegalVersions {

  /** Términos y condiciones de uso, Política de privacidad y Normas de la comunidad. */
  public static final String TERMS = "2026-12-07";

  /** Términos para establecimientos (dueños de barberías, salones de uñas y otros negocios). */
  public static final String BUSINESS_TERMS = "2026-12-07";

  private LegalVersions() {}
}
