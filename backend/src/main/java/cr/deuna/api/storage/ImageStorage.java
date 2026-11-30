package cr.deuna.api.storage;

/**
 * Dónde se guardan las fotos de los negocios. Producción: {@link CloudinaryImageStorage};
 * desarrollo: {@link LocalImageStorage}.
 */
public interface ImageStorage {

  /** {@code key} sirve para borrar; {@code url} es la dirección pública (optimizada). */
  record StoredImage(String key, String url) {}

  StoredImage store(byte[] data, String contentType, String folder);

  void delete(String key);
}
