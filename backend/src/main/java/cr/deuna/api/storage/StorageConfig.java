package cr.deuna.api.storage;

import cr.deuna.api.config.DeunaProperties;
import java.time.Clock;
import java.util.Locale;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.ResourceHandlerRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

@Configuration
public class StorageConfig implements WebMvcConfigurer {

  private final DeunaProperties properties;

  public StorageConfig(DeunaProperties properties) {
    this.properties = properties;
  }

  @Bean
  public ImageStorage imageStorage(Clock clock) {
    var storage = properties.storage();
    return switch (storage.provider().toLowerCase(Locale.ROOT)) {
      case "cloudinary" ->
          new CloudinaryImageStorage(
              storage.cloudinaryCloudName(),
              storage.cloudinaryApiKey(),
              storage.cloudinaryApiSecret(),
              clock);
      case "local" -> new LocalImageStorage(storage.localDir(), properties.publicApiUrl());
      default ->
          throw new IllegalStateException(
              "deuna.storage.provider desconocido: " + storage.provider() + " (usá local o cloudinary)");
    };
  }

  /** Solo con almacenamiento local: la API sirve las fotos subidas en desarrollo. */
  @Override
  public void addResourceHandlers(ResourceHandlerRegistry registry) {
    if ("local".equalsIgnoreCase(properties.storage().provider())) {
      var root =
          java.nio.file.Path.of(properties.storage().localDir()).toAbsolutePath().normalize();
      registry.addResourceHandler("/uploads/**").addResourceLocations(root.toUri().toString());
    }
  }
}
