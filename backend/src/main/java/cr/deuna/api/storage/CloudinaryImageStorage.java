package cr.deuna.api.storage;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Clock;
import java.time.Duration;
import java.util.HexFormat;
import java.util.Map;
import java.util.TreeMap;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.http.MediaType;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.web.client.RestClient;

/**
 * Fotos en Cloudinary (API de subida firmada). La URL guardada pide a Cloudinary que limite el
 * tamaño y elija calidad y formato automáticamente, para que carguen rápido en celular.
 */
public class CloudinaryImageStorage implements ImageStorage {

  private final String cloudName;
  private final String apiKey;
  private final String apiSecret;
  private final RestClient client;
  private final Clock clock;

  public CloudinaryImageStorage(String cloudName, String apiKey, String apiSecret, Clock clock) {
    if (isBlank(cloudName) || isBlank(apiKey) || isBlank(apiSecret)) {
      throw new IllegalStateException(
          "Faltan DEUNA_CLOUDINARY_CLOUD_NAME, DEUNA_CLOUDINARY_API_KEY o DEUNA_CLOUDINARY_API_SECRET.");
    }
    this.cloudName = cloudName;
    this.apiKey = apiKey;
    this.apiSecret = apiSecret;
    this.clock = clock;
    var timeouts = new SimpleClientHttpRequestFactory();
    timeouts.setConnectTimeout(Duration.ofSeconds(5));
    timeouts.setReadTimeout(Duration.ofSeconds(30));
    this.client = RestClient.builder().requestFactory(timeouts).build();
  }

  @Override
  @SuppressWarnings("unchecked")
  public StoredImage store(byte[] data, String contentType, String folder) {
    Map<String, String> signed = new TreeMap<>();
    signed.put("folder", "deuna/" + folder);
    signed.put("timestamp", Long.toString(clock.instant().getEpochSecond()));

    var form = new LinkedMultiValueMap<String, Object>();
    signed.forEach(form::add);
    form.add("api_key", apiKey);
    form.add("signature", sign(signed));
    form.add(
        "file",
        new ByteArrayResource(data) {
          @Override
          public String getFilename() {
            return "foto";
          }
        });

    Map<String, Object> response =
        client
            .post()
            .uri("https://api.cloudinary.com/v1_1/{cloud}/image/upload", cloudName)
            .contentType(MediaType.MULTIPART_FORM_DATA)
            .body(form)
            .retrieve()
            .body(Map.class);
    String publicId = (String) response.get("public_id");
    String secureUrl = (String) response.get("secure_url");
    String optimized = secureUrl.replace("/upload/", "/upload/c_limit,w_1600,q_auto,f_auto/");
    return new StoredImage(publicId, optimized);
  }

  @Override
  public void delete(String key) {
    Map<String, String> signed = new TreeMap<>();
    signed.put("public_id", key);
    signed.put("timestamp", Long.toString(clock.instant().getEpochSecond()));
    var form = new LinkedMultiValueMap<String, Object>();
    signed.forEach(form::add);
    form.add("api_key", apiKey);
    form.add("signature", sign(signed));
    client
        .post()
        .uri("https://api.cloudinary.com/v1_1/{cloud}/image/destroy", cloudName)
        .contentType(MediaType.MULTIPART_FORM_DATA)
        .body(form)
        .retrieve()
        .toBodilessEntity();
  }

  /** Firma de Cloudinary: SHA-1 de "a=1&b=2" (parámetros ordenados) + secreto. */
  public String sign(Map<String, String> sortedParams) {
    var joined = new StringBuilder();
    sortedParams.forEach(
        (k, v) -> {
          if (!joined.isEmpty()) {
            joined.append('&');
          }
          joined.append(k).append('=').append(v);
        });
    joined.append(apiSecret);
    try {
      byte[] digest =
          MessageDigest.getInstance("SHA-1")
              .digest(joined.toString().getBytes(StandardCharsets.UTF_8));
      return HexFormat.of().formatHex(digest);
    } catch (NoSuchAlgorithmException e) {
      throw new IllegalStateException(e);
    }
  }

  private static boolean isBlank(String value) {
    return value == null || value.isBlank();
  }
}
