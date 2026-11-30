package cr.deuna.api.storage;

import cr.deuna.api.shared.ApiException;

/**
 * Valida una imagen por su contenido real (firma de bytes), no por lo que dice el navegador:
 * solo JPEG, PNG o WebP de hasta 5 MB.
 */
public final class ImageValidator {

  public static final int MAX_BYTES = 5 * 1024 * 1024;

  private ImageValidator() {}

  /** Devuelve el tipo detectado ("image/jpeg", "image/png" o "image/webp"). */
  public static String detect(byte[] data) {
    if (data == null || data.length == 0) {
      throw ApiException.badRequest("BAD_IMAGE", "Elegí una foto.");
    }
    if (data.length > MAX_BYTES) {
      throw ApiException.badRequest("IMAGE_TOO_LARGE", "La foto pesa más de 5 MB.");
    }
    if (startsWith(data, 0xFF, 0xD8, 0xFF)) {
      return "image/jpeg";
    }
    if (startsWith(data, 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A)) {
      return "image/png";
    }
    if (data.length > 12
        && startsWith(data, 0x52, 0x49, 0x46, 0x46)
        && data[8] == 'W'
        && data[9] == 'E'
        && data[10] == 'B'
        && data[11] == 'P') {
      return "image/webp";
    }
    throw ApiException.badRequest("BAD_IMAGE", "Solo se aceptan fotos JPG, PNG o WebP.");
  }

  private static boolean startsWith(byte[] data, int... prefix) {
    if (data.length < prefix.length) {
      return false;
    }
    for (int i = 0; i < prefix.length; i++) {
      if ((data[i] & 0xFF) != prefix[i]) {
        return false;
      }
    }
    return true;
  }
}
