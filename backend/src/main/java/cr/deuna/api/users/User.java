package cr.deuna.api.users;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.Locale;
import java.util.UUID;

@Entity
@Table(name = "users")
public class User {

  @Id
  @GeneratedValue(strategy = GenerationType.UUID)
  private UUID id;

  @Column(nullable = false, length = 254)
  private String email;

  @Column(name = "password_hash", nullable = false, length = 100)
  private String passwordHash;

  @Column(name = "full_name", nullable = false, length = 120)
  private String fullName;

  @Column(length = 30)
  private String phone;

  @Enumerated(EnumType.STRING)
  @Column(nullable = false, length = 20)
  private Role role;

  @Column(name = "created_at", nullable = false)
  private Instant createdAt;

  @Column(name = "email_verified_at")
  private Instant emailVerifiedAt;

  @Column(name = "accepted_terms_at")
  private Instant acceptedTermsAt;

  @Column(name = "accepted_terms_version", length = 20)
  private String acceptedTermsVersion;

  @Column(name = "business_terms_accepted_at")
  private Instant businessTermsAcceptedAt;

  @Column(name = "business_terms_version", length = 20)
  private String businessTermsVersion;

  @Column(name = "deleted_at")
  private Instant deletedAt;

  /** Va en cada JWT (claim "sv"); subirla cierra todas las sesiones abiertas. */
  @Column(name = "session_version", nullable = false)
  private int sessionVersion;

  protected User() {}

  public User(
      String email, String passwordHash, String fullName, String phone, Role role, Instant now) {
    this.email = normalizeEmail(email);
    this.passwordHash = passwordHash;
    this.fullName = fullName.trim();
    this.phone = phone == null || phone.isBlank() ? null : phone.trim();
    this.role = role;
    this.createdAt = now;
  }

  public static String normalizeEmail(String email) {
    return email.trim().toLowerCase(Locale.ROOT);
  }

  /** Nombre público para reseñas: "Andrea S." (nunca el nombre completo ni el correo). */
  public static String publicName(String fullName) {
    String[] parts = fullName.trim().split("\\s+");
    if (parts.length == 1) {
      return parts[0];
    }
    return parts[0] + " " + parts[1].charAt(0) + ".";
  }

  public void updateProfile(String fullName, String phone) {
    this.fullName = fullName.trim();
    this.phone = phone == null || phone.isBlank() ? null : phone.trim();
  }

  public void markEmailVerified(Instant now) {
    if (emailVerifiedAt == null) {
      emailVerifiedAt = now;
    }
  }

  /** Constancia de que aceptó los Términos, la Privacidad y las Normas en esa versión. */
  public void acceptTerms(Instant now, String version) {
    this.acceptedTermsAt = now;
    this.acceptedTermsVersion = version;
  }

  /** Constancia de que el dueño aceptó los Términos para establecimientos en esa versión. */
  public void acceptBusinessTerms(Instant now, String version) {
    this.businessTermsAcceptedAt = now;
    this.businessTermsVersion = version;
  }

  public String getAcceptedTermsVersion() {
    return acceptedTermsVersion;
  }

  public Instant getBusinessTermsAcceptedAt() {
    return businessTermsAcceptedAt;
  }

  public String getBusinessTermsVersion() {
    return businessTermsVersion;
  }

  /** Cambiar la contraseña cierra todas las sesiones (por si la vieja estaba comprometida). */
  public void changePassword(String newHash) {
    this.passwordHash = newHash;
    revokeSessions();
  }

  public void revokeSessions() {
    this.sessionVersion++;
  }

  public int getSessionVersion() {
    return sessionVersion;
  }

  /**
   * Eliminación de cuenta: se borran los datos personales y se conserva la fila (las reservas y
   * reseñas pasadas la referencian). El correo queda inutilizable para iniciar sesión.
   */
  public void anonymize(String unusableHash, Instant now) {
    this.email = "eliminado-" + id + "@deuna.invalid";
    this.fullName = "Usuario eliminado";
    this.phone = null;
    this.passwordHash = unusableHash;
    this.deletedAt = now;
    revokeSessions();
  }

  public boolean isEmailVerified() {
    return emailVerifiedAt != null;
  }

  public boolean isDeleted() {
    return deletedAt != null;
  }

  public UUID getId() {
    return id;
  }

  public String getEmail() {
    return email;
  }

  public String getPasswordHash() {
    return passwordHash;
  }

  public String getFullName() {
    return fullName;
  }

  public String getPhone() {
    return phone;
  }

  public Role getRole() {
    return role;
  }

  public Instant getCreatedAt() {
    return createdAt;
  }
}
