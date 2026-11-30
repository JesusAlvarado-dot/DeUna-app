package cr.deuna.api.storage;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.UUID;

/** Desarrollo: guarda las fotos en disco y las sirve la propia API en {@code /uploads/**}. */
public class LocalImageStorage implements ImageStorage {

  private final Path root;
  private final String publicBaseUrl;

  public LocalImageStorage(String directory, String publicApiUrl) {
    this.root = Path.of(directory).toAbsolutePath().normalize();
    this.publicBaseUrl = publicApiUrl.replaceAll("/+$", "") + "/uploads/";
  }

  public Path root() {
    return root;
  }

  @Override
  public StoredImage store(byte[] data, String contentType, String folder) {
    String extension =
        switch (contentType) {
          case "image/png" -> ".png";
          case "image/webp" -> ".webp";
          default -> ".jpg";
        };
    String key = folder + "/" + UUID.randomUUID() + extension;
    try {
      Path target = root.resolve(key).normalize();
      if (!target.startsWith(root)) {
        throw new IllegalArgumentException("Ruta inválida");
      }
      Files.createDirectories(target.getParent());
      Files.write(target, data);
    } catch (IOException e) {
      throw new UncheckedIOException(e);
    }
    return new StoredImage(key, publicBaseUrl + key);
  }

  @Override
  public void delete(String key) {
    try {
      Path target = root.resolve(key).normalize();
      if (target.startsWith(root)) {
        Files.deleteIfExists(target);
      }
    } catch (IOException e) {
      throw new UncheckedIOException(e);
    }
  }
}
