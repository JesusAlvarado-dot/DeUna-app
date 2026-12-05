package cr.deuna.api.demo;

import cr.deuna.api.legal.LegalVersions;
import cr.deuna.api.billing.CommissionService;
import cr.deuna.api.billing.Promotion;
import cr.deuna.api.billing.PromotionRepository;
import cr.deuna.api.bookings.Booking;
import cr.deuna.api.bookings.BookingRepository;
import cr.deuna.api.bookings.BookingStatus;
import cr.deuna.api.businesses.Business;
import cr.deuna.api.businesses.BusinessHours;
import cr.deuna.api.businesses.BusinessHoursRepository;
import cr.deuna.api.businesses.BusinessPhoto;
import cr.deuna.api.businesses.BusinessPhotoRepository;
import cr.deuna.api.businesses.BusinessRepository;
import cr.deuna.api.businesses.ServiceKind;
import cr.deuna.api.businesses.ServiceOffering;
import cr.deuna.api.businesses.ServiceOfferingRepository;
import cr.deuna.api.businesses.StaffMember;
import cr.deuna.api.businesses.StaffRepository;
import cr.deuna.api.config.DeunaProperties;
import cr.deuna.api.config.TimeConfig;
import cr.deuna.api.reviews.Review;
import cr.deuna.api.reviews.ReviewRepository;
import cr.deuna.api.users.Role;
import cr.deuna.api.users.User;
import cr.deuna.api.users.UserRepository;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Datos FICTICIOS de demostración: barberías, dueños, barberos, servicios, reseñas e historial.
 *
 * <p>Solo corre con {@code deuna.demo.enabled=true} (perfil demo) y solo si la base no tiene
 * usuarios. Ningún nombre corresponde a un negocio o persona real.
 */
@Component
@ConditionalOnProperty(name = "deuna.demo.enabled", havingValue = "true")
class DemoDataSeeder implements ApplicationRunner {

  private static final Logger log = LoggerFactory.getLogger(DemoDataSeeder.class);
  static final String DEMO_DOMAIN = "@demo.deuna.cr";

  private final UserRepository users;
  private final BusinessRepository businesses;
  private final BusinessHoursRepository hours;
  private final BusinessPhotoRepository photos;
  private final ServiceOfferingRepository services;
  private final StaffRepository staff;
  private final BookingRepository bookings;
  private final ReviewRepository reviews;
  private final PasswordEncoder passwordEncoder;
  private final TransactionTemplate tx;
  private final DeunaProperties properties;
  private final PromotionRepository promotions;
  private final CommissionService commissions;
  private final JdbcClient jdbc;
  private final Clock clock;

  DemoDataSeeder(
      UserRepository users,
      BusinessRepository businesses,
      BusinessHoursRepository hours,
      BusinessPhotoRepository photos,
      ServiceOfferingRepository services,
      StaffRepository staff,
      BookingRepository bookings,
      ReviewRepository reviews,
      PasswordEncoder passwordEncoder,
      TransactionTemplate tx,
      DeunaProperties properties,
      PromotionRepository promotions,
      CommissionService commissions,
      JdbcClient jdbc,
      Clock clock) {
    this.users = users;
    this.businesses = businesses;
    this.hours = hours;
    this.photos = photos;
    this.services = services;
    this.staff = staff;
    this.bookings = bookings;
    this.reviews = reviews;
    this.passwordEncoder = passwordEncoder;
    this.tx = tx;
    this.properties = properties;
    this.promotions = promotions;
    this.commissions = commissions;
    this.jdbc = jdbc;
    this.clock = clock;
  }

  // ---------- Catálogo ficticio ----------

  private record ShopSeed(
      String slug,
      String name,
      String description,
      String address,
      String district,
      String canton,
      String province,
      double lat,
      double lng,
      int hue,
      double priceFactor,
      boolean opensSunday,
      List<String> staffNames) {}

  private record ServiceSeed(
      String name, String description, int minutes, long basePrice, ServiceKind kind) {}

  private static final List<ShopSeed> SHOPS =
      List.of(
          new ShopSeed(
              "la-esquina",
              "Barbería La Esquina",
              "Barbería de barrio con estilo moderno. Cortes clásicos y fades, café de cortesía"
                  + " y buena música.",
              "Calle 33, 75 m norte del parque",
              "Escalante",
              "San José",
              "San José",
              9.9339,
              -84.0648,
              12,
              1.0,
              true,
              List.of("Kevin Mora", "Andrés Solano", "Daniela Vega")),
          new ShopSeed(
              "corte-tico",
              "El Corte Tico",
              "Frente a la U. Precios para estudiantes y atención rápida sin perder el detalle.",
              "Avenida Central, 200 m este de la iglesia",
              "San Pedro",
              "Montes de Oca",
              "San José",
              9.9327,
              -84.0510,
              200,
              0.9,
              false,
              List.of("Brayan Castro", "Jordan Villalobos")),
          new ShopSeed(
              "navaja-fina",
              "Navaja Fina Studio",
              "Experiencia premium: toalla caliente, productos importados y citas sin prisa.",
              "Centro comercial El Roble, local 4",
              "Escazú",
              "Escazú",
              "San José",
              9.9187,
              -84.1393,
              280,
              1.25,
              true,
              List.of("Diego Alfaro", "Steven Rojas", "Josué Campos", "Marco Leiva")),
          new ShopSeed(
              "don-chepe",
              "Barbería Don Chepe",
              "Tradición herediana desde siempre. Cortes de toda la vida y conversación de"
                  + " sobra.",
              "Costado sur del parque central",
              "Heredia",
              "Heredia",
              "Heredia",
              9.9986,
              -84.1165,
              30,
              0.95,
              false,
              List.of("Allan Méndez", "Randall Picado")),
          new ShopSeed(
              "fade-factory",
              "Fade Factory",
              "Especialistas en degradados, diseños y líneas. Si lo imaginás, lo cortamos.",
              "Plaza Freses, segundo piso",
              "Curridabat",
              "Curridabat",
              "San José",
              9.9137,
              -84.0340,
              160,
              1.1,
              true,
              List.of("Fabián Herrera", "Gerson Salas", "Yeison Arias")),
          new ShopSeed(
              "guaria",
              "Barbería Guaria",
              "Ambiente tranquilo, atención personalizada y servicio para toda la familia.",
              "Del Más x Menos, 150 m oeste",
              "Santa Ana",
              "Santa Ana",
              "San José",
              9.9320,
              -84.1828,
              320,
              1.05,
              false,
              List.of("Cristian Núñez", "Óscar Madrigal")),
          new ShopSeed(
              "pura-barba",
              "Pura Barba",
              "Todo sobre barba: perfilado, diseño, tinte y tratamientos.",
              "Calle 2, frente al mercado",
              "Alajuela",
              "Alajuela",
              "Alajuela",
              10.0160,
              -84.2135,
              45,
              1.0,
              true,
              List.of("Luis Fernando Soto", "Johan Barquero")),
          new ShopSeed(
              "old-school",
              "Old School Cartago",
              "Barbería clásica con sillones antiguos y navaja tradicional.",
              "100 m norte de las Ruinas",
              "Oriental",
              "Cartago",
              "Cartago",
              9.8641,
              -83.9196,
              220,
              0.9,
              false,
              List.of("Pablo Cordero", "Isaac Montero")));

  private static final List<ServiceSeed> SERVICES =
      List.of(
          new ServiceSeed(
              "Corte clásico", "Corte con máquina y tijera, lavado incluido.", 30, 4000, ServiceKind.CORTE),
          new ServiceSeed(
              "Fade / degradado", "Degradado a la medida, acabado con navaja.", 45, 5000, ServiceKind.FADE),
          new ServiceSeed(
              "Corte + barba", "Corte completo y perfilado de barba.", 60, 6500, ServiceKind.CORTE_BARBA),
          new ServiceSeed("Perfilado de barba", "Contorno y rebaje de barba.", 30, 3000, ServiceKind.BARBA),
          new ServiceSeed(
              "Barba con toalla caliente",
              "Afeitado tradicional con toalla caliente.",
              30,
              3500,
              ServiceKind.BARBA),
          new ServiceSeed("Corte de niño", "Para menores de 12 años.", 30, 3000, ServiceKind.NINO));

  private static final List<String> SPECIALTIES =
      List.of(
          "Fades y degradados",
          "Cortes clásicos",
          "Barba y toalla caliente",
          "Diseños y líneas",
          "Cortes para niños");

  private static final List<String> REVIEWERS =
      List.of(
          "Daniel Quesada",
          "Mariana Rojas",
          "José Pablo Vargas",
          "Valeria Jiménez",
          "Luis Diego Mora",
          "Fabiola Araya",
          "Esteban Chacón",
          "Natalia Brenes",
          "Kendall Ulate",
          "Sofía Calderón");

  private static final List<Map.Entry<Integer, String>> REVIEW_TEXTS =
      List.of(
          Map.entry(5, "Excelente corte, puntual y el lugar muy limpio. ¡Pura vida!"),
          Map.entry(5, "El fade quedó perfecto. De una vuelvo."),
          Map.entry(4, "Buen servicio, aunque esperé unos minutos de más."),
          Map.entry(5, "Muy profesionales y buena vibra. Recomendado."),
          Map.entry(5, "La barba quedó impecable con la toalla caliente."),
          Map.entry(4, "Precio justo y buen ambiente."),
          Map.entry(3, "El corte bien, pero el parqueo es complicado."),
          Map.entry(5, "Atención de primera, sabe lo que hace."),
          Map.entry(4, "Todo bien, reservé por la app y me atendieron a la hora."),
          Map.entry(5, "Lo mejor de la zona, sin duda."));

  @Override
  public void run(ApplicationArguments args) {
    if (users.count() > 0) {
      log.info("Datos de demostración ya cargados; no se vuelven a crear.");
      return;
    }
    String password = properties.demo().password();
    if (password == null || password.isBlank()) {
      log.warn("deuna.demo.password vacío: no se cargan datos de demostración.");
      return;
    }
    tx.executeWithoutResult(status -> seed(passwordEncoder.encode(password)));
    log.info(
        "Datos de demostración cargados: {} barberías ficticias. Cliente: cliente{}  Dueño: dueno.la-esquina{}  Admin: admin{}",
        SHOPS.size(),
        DEMO_DOMAIN,
        DEMO_DOMAIN,
        DEMO_DOMAIN);
  }

  static final UUID LAUNCH_PROMOTION = UUID.fromString("6f1c2a3e-0000-4000-8000-000000000001");

  private void seed(String passwordHash) {
    Instant now = clock.instant();
    LocalDate today = LocalDate.now(clock.withZone(TimeConfig.COSTA_RICA));

    User demoCustomer =
        verified(
            new User(
                "cliente" + DEMO_DOMAIN,
                passwordHash,
                "Andrea Solís",
                "8888-0000",
                Role.CUSTOMER,
                now));
    List<User> reviewers = new ArrayList<>();
    for (int i = 0; i < REVIEWERS.size(); i++) {
      reviewers.add(
          verified(
              new User(
                  "cliente%02d%s".formatted(i + 1, DEMO_DOMAIN),
                  passwordHash,
                  REVIEWERS.get(i),
                  null,
                  Role.CUSTOMER,
                  now)));
    }

    verified(
        new User(
            "admin" + DEMO_DOMAIN, passwordHash, "Administración DEUNA", null, Role.ADMIN, now));

    List<UUID> businessIds = new ArrayList<>();
    for (int shopIndex = 0; shopIndex < SHOPS.size(); shopIndex++) {
      ShopSeed shop = SHOPS.get(shopIndex);
      User owner =
          verified(
              new User(
                  "dueno." + shop.slug() + DEMO_DOMAIN,
                  passwordHash,
                  "Dueño de " + shop.name(),
                  null,
                  Role.BUSINESS_OWNER,
                  now));
      Business business =
          new Business(
              owner.getId(),
              "barberia",
              shop.name(),
              shop.address(),
              shop.lat(),
              shop.lng(),
              shop.hue(),
              now);
      business.updateInfo(
          shop.name(),
          shop.description(),
          "2222-%04d".formatted(1000 + shopIndex * 111),
          shop.address(),
          shop.district(),
          shop.canton(),
          shop.province(),
          shop.lat(),
          shop.lng());
      business = businesses.save(business);
      businessIds.add(business.getId());

      List<BusinessHours> week = new ArrayList<>();
      for (int day = 1; day <= 5; day++) {
        week.add(new BusinessHours(business.getId(), day, 9 * 60, 19 * 60));
      }
      week.add(new BusinessHours(business.getId(), 6, 8 * 60, 17 * 60));
      if (shop.opensSunday()) {
        week.add(new BusinessHours(business.getId(), 7, 9 * 60, 14 * 60));
      }
      hours.saveAll(week);

      List<String> captions = List.of("Fachada", "Sillones", "Zona de espera", "Trabajo terminado");
      for (int p = 0; p < captions.size(); p++) {
        photos.save(new BusinessPhoto(business.getId(), null, captions.get(p), p));
      }

      List<ServiceOffering> shopServices = new ArrayList<>();
      for (int s = 0; s < SERVICES.size(); s++) {
        ServiceSeed seed = SERVICES.get(s);
        long price = Math.round(seed.basePrice() * shop.priceFactor() / 500.0) * 500;
        var offering =
            new ServiceOffering(
                business.getId(), seed.name(), seed.description(), seed.minutes(), price, s, now);
        offering.setKind(seed.kind());
        shopServices.add(services.save(offering));
      }

      List<StaffMember> team = new ArrayList<>();
      for (int m = 0; m < shop.staffNames().size(); m++) {
        String specialty = SPECIALTIES.get((shopIndex + m) % SPECIALTIES.size());
        team.add(
            staff.save(
                new StaffMember(
                    business.getId(),
                    shop.staffNames().get(m),
                    specialty,
                    "Barbero de " + shop.name() + ". Especialidad: " + specialty.toLowerCase() + ".",
                    m,
                    now)));
      }

      seedHistory(business, shopIndex, shopServices, team, reviewers, today, now);
      seedUpcoming(business, shopIndex, shopServices, team, reviewers, week, today, now);

      if (shopIndex == 0) {
        // Una cita completada SIN reseña para que la cliente demo pueda probar reseñar.
        ServiceOffering service = shopServices.getFirst();
        StaffMember member = team.getFirst();
        bookings.save(
            Booking.withStatus(
                business.getId(),
                member.getId(),
                service.getId(),
                demoCustomer.getId(),
                service.getName(),
                member.getDisplayName(),
                service.getPriceCrc(),
                service.getDurationMinutes(),
                at(today.minusDays(4), 16 * 60),
                BookingStatus.COMPLETED,
                now));
      }
    }
    seedPromotionAndCommissions(businessIds, today, now);
  }

  /**
   * Promoción de lanzamiento activa desde hace un mes, con las 5 primeras barberías como
   * fundadoras, y comisiones liquidadas para el historial (en orden, como habría pasado).
   */
  private void seedPromotionAndCommissions(List<UUID> businessIds, LocalDate today, Instant now) {
    Promotion launch = promotions.findById(LAUNCH_PROMOTION).orElseThrow();
    launch.update(
        new Promotion.Terms(
            launch.getName(),
            true,
            today.minusDays(30),
            today.plusDays(60),
            launch.getMaxBusinesses(),
            launch.getMaxPerBusinessMonth(),
            launch.getMaxPerMonth(),
            launch.getMaxTotal(),
            launch.getSubsidyBudgetCrc(),
            launch.getLaunchBudgetCrc()),
        now);
    promotions.flush();
    for (UUID id : businessIds.subList(0, Math.min(5, businessIds.size()))) {
      jdbc.sql("INSERT INTO promotion_businesses (promotion_id, business_id) VALUES (:p, :b)")
          .param("p", LAUNCH_PROMOTION)
          .param("b", id)
          .update();
    }
    bookings.flush();
    bookings.findAll().stream()
        .filter(b -> b.getStatus() == BookingStatus.COMPLETED)
        .sorted(java.util.Comparator.comparing(Booking::getStartsAt))
        .forEach(commissions::settle);
  }

  /** Citas completadas en las últimas semanas, cada una con su reseña verificada. */
  private void seedHistory(
      Business business,
      int shopIndex,
      List<ServiceOffering> shopServices,
      List<StaffMember> team,
      List<User> reviewers,
      LocalDate today,
      Instant now) {
    int count = 5 + (shopIndex * 3) % 6;
    for (int k = 0; k < count; k++) {
      User reviewer = reviewers.get((k + shopIndex) % reviewers.size());
      StaffMember member = team.get(k % team.size());
      ServiceOffering service = shopServices.get((k + shopIndex) % 3);
      LocalDate day = today.minusDays(2L + k * 3L);
      Instant start = at(day, 10 * 60 + (k % 4) * 90);
      Booking booking =
          bookings.save(
              Booking.withStatus(
                  business.getId(),
                  member.getId(),
                  service.getId(),
                  reviewer.getId(),
                  service.getName(),
                  member.getDisplayName(),
                  service.getPriceCrc(),
                  service.getDurationMinutes(),
                  start,
                  BookingStatus.COMPLETED,
                  now));
      var text = REVIEW_TEXTS.get((k * 3 + shopIndex) % REVIEW_TEXTS.size());
      reviews.save(
          new Review(
              booking.getId(),
              business.getId(),
              member.getId(),
              reviewer.getId(),
              text.getKey(),
              text.getValue(),
              booking.getEndsAt().plusSeconds(3600)));
      businesses.addRating(business.getId(), text.getKey());
    }
  }

  /** Agenda próxima para que el panel del negocio tenga solicitudes y citas. */
  private void seedUpcoming(
      Business business,
      int shopIndex,
      List<ServiceOffering> shopServices,
      List<StaffMember> team,
      List<User> reviewers,
      List<BusinessHours> week,
      LocalDate today,
      Instant now) {
    LocalDate next = nextOpenDay(today.plusDays(1), week);
    LocalDate after = nextOpenDay(next.plusDays(1), week);
    var plan =
        List.of(
            new Object[] {next, 10 * 60, 0, BookingStatus.PENDING},
            new Object[] {next, 11 * 60, 0, BookingStatus.CONFIRMED},
            new Object[] {next, 15 * 60, 1, BookingStatus.PENDING},
            new Object[] {after, 9 * 60 + 30, 1, BookingStatus.CONFIRMED});
    int i = 0;
    for (Object[] row : plan) {
      StaffMember member = team.get((Integer) row[2] % team.size());
      ServiceOffering service = shopServices.get((i + shopIndex) % 3);
      User customer = reviewers.get((i * 2 + shopIndex) % reviewers.size());
      bookings.save(
          Booking.withStatus(
              business.getId(),
              member.getId(),
              service.getId(),
              customer.getId(),
              service.getName(),
              member.getDisplayName(),
              service.getPriceCrc(),
              service.getDurationMinutes(),
              at((LocalDate) row[0], (Integer) row[1]),
              (BookingStatus) row[3],
              now));
      i++;
    }

    // Hoy: una cita que ya empezó (para probar "Completar") si la hora lo permite.
    ZonedDateTime local = now.atZone(TimeConfig.COSTA_RICA);
    int minuteNow = local.getHour() * 60 + local.getMinute();
    var todayHours =
        week.stream().filter(h -> h.getDayOfWeek() == today.getDayOfWeek().getValue()).findFirst();
    if (todayHours.isPresent()) {
      int startedAt = (minuteNow / 30) * 30 - 30;
      if (startedAt >= todayHours.get().getOpenMinute()
          && startedAt + 30 <= todayHours.get().getCloseMinute()) {
        StaffMember member = team.getLast();
        ServiceOffering service = shopServices.getFirst();
        bookings.save(
            Booking.withStatus(
                business.getId(),
                member.getId(),
                service.getId(),
                reviewers.get((shopIndex + 5) % reviewers.size()).getId(),
                service.getName(),
                member.getDisplayName(),
                service.getPriceCrc(),
                service.getDurationMinutes(),
                at(today, startedAt),
                BookingStatus.CONFIRMED,
                now));
      }
    }
  }

  /** Las cuentas ficticias nacen con el correo verificado (no hay buzón real que verificar). */
  private User verified(User user) {
    Instant now = clock.instant();
    user.markEmailVerified(now);
    user.acceptTerms(now, LegalVersions.TERMS);
    return users.save(user);
  }

  private static LocalDate nextOpenDay(LocalDate from, List<BusinessHours> week) {
    LocalDate day = from;
    for (int i = 0; i < 7; i++) {
      int dow = day.getDayOfWeek().getValue();
      if (week.stream().anyMatch(h -> h.getDayOfWeek() == dow)) {
        return day;
      }
      day = day.plusDays(1);
    }
    return from;
  }

  private static Instant at(LocalDate date, int minuteOfDay) {
    return date.atStartOfDay(TimeConfig.COSTA_RICA).plusMinutes(minuteOfDay).toInstant();
  }
}
