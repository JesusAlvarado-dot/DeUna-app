package cr.deuna.api.support;

import cr.deuna.api.businesses.Business;
import cr.deuna.api.businesses.BusinessHours;
import cr.deuna.api.businesses.BusinessHoursRepository;
import cr.deuna.api.businesses.BusinessRepository;
import cr.deuna.api.businesses.ServiceKind;
import cr.deuna.api.businesses.ServiceOffering;
import cr.deuna.api.businesses.ServiceOfferingRepository;
import cr.deuna.api.businesses.StaffMember;
import cr.deuna.api.businesses.StaffRepository;
import cr.deuna.api.users.Role;
import cr.deuna.api.users.User;
import cr.deuna.api.users.UserRepository;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.boot.test.context.TestComponent;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.transaction.support.TransactionTemplate;

/** Crea negocios y usuarios aislados por prueba (correos y nombres únicos). */
@TestComponent
public class Fixtures {

  private final UserRepository users;
  private final BusinessRepository businesses;
  private final BusinessHoursRepository hours;
  private final ServiceOfferingRepository services;
  private final StaffRepository staff;
  private final PasswordEncoder passwordEncoder;
  private final TransactionTemplate tx;

  public Fixtures(
      UserRepository users,
      BusinessRepository businesses,
      BusinessHoursRepository hours,
      ServiceOfferingRepository services,
      StaffRepository staff,
      PasswordEncoder passwordEncoder,
      TransactionTemplate tx) {
    this.users = users;
    this.businesses = businesses;
    this.hours = hours;
    this.services = services;
    this.staff = staff;
    this.passwordEncoder = passwordEncoder;
    this.tx = tx;
  }

  public record Shop(
      User owner, Business business, List<StaffMember> staff, ServiceOffering haircut) {}

  public User user(Role role) {
    String email = role.name().toLowerCase() + "-" + UUID.randomUUID() + "@prueba.cr";
    return users.save(
        new User(email, passwordEncoder.encode("clave-segura-1"), "Persona Prueba", null, role, Instant.EPOCH));
  }

  /** Salón de uñas abierto los lunes de 9:00 a 12:00, con una manicurista y una manicura de 60 min. */
  public Shop nailSalon(String name, double lat, double lng) {
    return tx.execute(
        status -> {
          User owner = user(Role.BUSINESS_OWNER);
          Business business =
              businesses.save(
                  new Business(owner.getId(), "unas", name, "Dirección de prueba", lat, lng, 330, Instant.EPOCH));
          hours.save(new BusinessHours(business.getId(), 1, 9 * 60, 12 * 60));
          StaffMember manicurist =
              staff.save(new StaffMember(business.getId(), "Manicurista Uno", null, null, 0, Instant.EPOCH));
          var mani =
              new ServiceOffering(business.getId(), "Manicura", null, 60, 7000, 0, Instant.EPOCH);
          mani.setKind(ServiceKind.MANICURA);
          return new Shop(owner, business, List.of(manicurist), services.save(mani));
        });
  }

  /** Barbería abierta los lunes de 9:00 a 12:00, con dos barberos y un corte de 30 min (₡4.000). */
  public Shop shop(String name, double lat, double lng) {
    return tx.execute(
        status -> {
          User owner = user(Role.BUSINESS_OWNER);
          Business business =
              businesses.save(
                  new Business(owner.getId(), "barberia", name, "Dirección de prueba", lat, lng, 10, Instant.EPOCH));
          hours.save(new BusinessHours(business.getId(), 1, 9 * 60, 12 * 60));
          StaffMember first =
              staff.save(new StaffMember(business.getId(), "Barbero Uno", null, null, 0, Instant.EPOCH));
          StaffMember second =
              staff.save(new StaffMember(business.getId(), "Barbero Dos", null, null, 1, Instant.EPOCH));
          var corte = new ServiceOffering(business.getId(), "Corte clásico", null, 30, 4000, 0, Instant.EPOCH);
          corte.setKind(ServiceKind.CORTE);
          ServiceOffering haircut = services.save(corte);
          return new Shop(owner, business, List.of(first, second), haircut);
        });
  }
}
