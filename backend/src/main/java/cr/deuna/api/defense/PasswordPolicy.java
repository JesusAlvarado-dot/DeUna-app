package cr.deuna.api.defense;

import cr.deuna.api.shared.ApiException;
import java.text.Normalizer;
import java.util.Locale;
import java.util.Set;

/**
 * Contraseñas: además del largo (8 a 72, validado en los DTO), se rechazan las que aparecen
 * primero en cualquier diccionario de ataque y las que repiten el correo.
 *
 * <p>Se compara sin mayúsculas, sin tildes y sin los números del final ("Costarica2024" cae igual
 * que "costarica").
 */
public final class PasswordPolicy {

  private static final Set<String> COMMON =
      Set.of(
          "password", "contrasena", "clave", "secreto", "qwerty", "qwertyuiop", "asdfghjk",
          "asdfghjkl", "zxcvbnm", "abc", "abcd", "abcdef", "abcdefg", "abcdefgh", "abcd1234",
          "iloveyou", "teamo", "teamomucho", "amor", "amorcito", "princesa", "princess",
          "monkey", "dragon", "letmein", "welcome", "bienvenido", "admin", "administrator",
          "administrador", "root", "test", "prueba", "usuario", "user", "login", "master",
          "football", "futbol", "saprissa", "liga", "alajuelense", "herediano", "barcelona",
          "realmadrid", "messi", "cristiano", "superman", "batman", "pokemon", "starwars",
          "sunshine", "shadow", "michael", "jesus", "jesucristo", "dios", "diosesamor",
          "costarica", "puravida", "ticos", "tico", "sanjose", "heredia", "cartago",
          "alajuela", "deuna", "deunacr", "barberia", "barber", "barbero", "manicura",
          "unas", "nails", "corte", "fade", "mama", "papa", "familia", "hola", "holamundo",
          "hello", "helloworld", "trustno", "whatever", "freedom", "passw0rd", "p4ssw0rd",
          "contrasenha", "changeme", "cambiar", "cambiame", "nueva", "nuevaclave", "default");

  private PasswordPolicy() {}

  /** Lanza WEAK_PASSWORD si la clave es demasiado fácil de adivinar. */
  public static void check(String password, String email) {
    if (password == null) {
      return;
    }
    String normalized = normalize(password);
    String stem = normalized.replaceAll("[0-9!@#$%^&*._\\-]+$", "");
    if (normalized.chars().distinct().count() <= 2) {
      throw weak("Usá una contraseña con más variedad de caracteres.");
    }
    if (normalized.matches("[0-9]+")
        || isSequence(normalized)
        || COMMON.contains(normalized)
        || COMMON.contains(stem)) {
      throw weak("Esa contraseña es de las primeras que prueba un atacante. Elegí otra.");
    }
    if (email != null && email.contains("@")) {
      String local = normalize(email.substring(0, email.indexOf('@')));
      if (local.length() >= 4 && normalized.contains(local)) {
        throw weak("La contraseña no puede contener tu correo.");
      }
    }
  }

  private static boolean isSequence(String s) {
    String digits = "01234567890123456789";
    String letters = "abcdefghijklmnopqrstuvwxyz";
    String reversed = new StringBuilder(digits).reverse().toString();
    return digits.contains(s) || reversed.contains(s) || letters.contains(s);
  }

  private static String normalize(String s) {
    return Normalizer.normalize(s, Normalizer.Form.NFD)
        .replaceAll("\\p{M}", "")
        .toLowerCase(Locale.ROOT)
        .trim();
  }

  private static ApiException weak(String message) {
    return ApiException.badRequest("WEAK_PASSWORD", message);
  }
}
