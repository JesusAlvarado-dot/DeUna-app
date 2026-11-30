package cr.deuna.api.auth;

import cr.deuna.api.config.DeunaProperties;
import cr.deuna.api.users.Role;
import cr.deuna.api.users.UserRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.stereotype.Component;

/**
 * Primer administrador: si {@code DEUNA_BOOTSTRAP_ADMIN_EMAIL} está definido y esa cuenta no
 * existe, se crea como ADMIN y se le envía el enlace para definir su contraseña. No hay
 * contraseñas de administrador en variables de entorno ni en el código.
 */
@Component
class AdminBootstrap implements ApplicationRunner {

  private static final Logger log = LoggerFactory.getLogger(AdminBootstrap.class);

  private final DeunaProperties properties;
  private final UserRepository users;
  private final AccountService accounts;

  AdminBootstrap(DeunaProperties properties, UserRepository users, AccountService accounts) {
    this.properties = properties;
    this.users = users;
    this.accounts = accounts;
  }

  @Override
  public void run(ApplicationArguments args) {
    String email = properties.bootstrapAdminEmail();
    if (email == null || email.isBlank()) {
      return;
    }
    var existing = users.findByEmail(cr.deuna.api.users.User.normalizeEmail(email));
    if (existing.isPresent()) {
      if (existing.get().getRole() != Role.ADMIN) {
        log.warn("DEUNA_BOOTSTRAP_ADMIN_EMAIL apunta a una cuenta que no es administradora.");
      }
      return;
    }
    accounts.invite(
        email,
        "Administración DEUNA",
        Role.ADMIN,
        "Se creó tu cuenta de administración de DEUNA. Definí tu contraseña para entrar al panel.");
    log.info("Administrador inicial creado; se envió el enlace para definir la contraseña.");
  }
}
