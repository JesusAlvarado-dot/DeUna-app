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
      List<String> staffNames,
      String category) {

    /** Barbería (la categoría con la que arrancó DEUNA). */
    ShopSeed(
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
        List<String> staffNames) {
      this(
          slug, name, description, address, district, canton, province, lat, lng, hue,
          priceFactor, opensSunday, staffNames, "barberia");
    }
  }

  /** Lo que cambia según la categoría: servicios, especialidades, reseñas y fotos. */
  private record CategoryKit(
      List<ServiceSeed> services,
      List<String> specialties,
      List<Map.Entry<Integer, String>> reviewTexts,
      List<String> photoCaptions,
      String staffTitle) {}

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

  /** Salones de uñas ficticios en el GAM (manicuristas). */
  private static final List<ShopSeed> NAIL_SHOPS =
      List.of(
          new ShopSeed(
              "esmalte-co",
              "Esmalte & Co.",
              "Manicura y pedicura con productos libres de tóxicos. Ambiente tranquilo y café de"
                  + " cortesía.",
              "Del Centro Comercial Plaza Rohrmoser, 100 m oeste",
              "Pavas",
              "San José",
              "San José",
              9.9420,
              -84.1105,
              330,
              1.0,
              true,
              List.of("María José Chaves", "Karla Esquivel", "Tatiana Ureña"),
              "unas"),
          new ShopSeed(
              "nail-bar-guayabo",
              "Nail Bar Guayabo",
              "Semipermanente, acrílicas y nail art. Si lo traés en foto, lo hacemos.",
              "Plaza Guayabos, local 12",
              "Sánchez",
              "Curridabat",
              "San José",
              9.9105,
              -84.0255,
              300,
              1.15,
              true,
              List.of("Paola Granados", "Wendy Alvarado", "Melissa Obando"),
              "unas"),
          new ShopSeed(
              "manos-de-seda",
              "Manos de Seda",
              "Salón familiar con más de diez años en Heredia. Pedicura spa y atención sin prisa.",
              "Del Palacio de los Deportes, 200 m norte",
              "Heredia",
              "Heredia",
              "Heredia",
              9.9958,
              -84.1290,
              350,
              0.9,
              false,
              List.of("Ana Lucía Murillo", "Rebeca Sibaja"),
              "unas"),
          new ShopSeed(
              "coral-nails",
              "Coral Nails Studio",
              "Estudio moderno especializado en manicura rusa y uñas esculpidas.",
              "Calle principal de Moravia, frente a Lincoln Plaza",
              "San Vicente",
              "Moravia",
              "San José",
              9.9612,
              -84.0498,
              10,
              1.2,
              false,
              List.of("Fiorella Campos", "Daniel Arce"),
              "unas"),
          new ShopSeed(
              "unas-de-mari",
              "Las Uñas de Mari",
              "Precios accesibles y trato de casa. Manicura, pedicura y diseños sencillos.",
              "Costado este de la iglesia de Desamparados",
              "Desamparados",
              "Desamparados",
              "San José",
              9.8975,
              -84.0700,
              290,
              0.85,
              true,
              List.of("Marianela Quirós", "Jimena Rodríguez"),
              "unas"));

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

  private static final List<ServiceSeed> NAIL_SERVICES =
      List.of(
          new ServiceSeed(
              "Manicura tradicional",
              "Limado, cutícula, hidratación y esmalte tradicional.",
              45,
              7000,
              ServiceKind.MANICURA),
          new ServiceSeed(
              "Manicura semipermanente",
              "Esmalte en gel que dura hasta tres semanas. Incluye preparación de la uña.",
              60,
              12000,
              ServiceKind.SEMIPERMANENTE),
          new ServiceSeed(
              "Pedicura spa",
              "Exfoliación, masaje y esmalte. Pies listos para sandalias.",
              60,
              12000,
              ServiceKind.PEDICURA),
          new ServiceSeed(
              "Uñas acrílicas (set completo)",
              "Extensión con acrílico, forma y largo a elección.",
              120,
              20000,
              ServiceKind.ACRILICAS),
          new ServiceSeed(
              "Mani + pedi tradicional",
              "Manicura y pedicura tradicionales en la misma cita.",
              90,
              17000,
              ServiceKind.MANI_PEDI),
          new ServiceSeed(
              "Retiro de semipermanente",
              "Retiro cuidadoso sin dañar la uña natural.",
              30,
              4000,
              ServiceKind.OTRO));

  private static final List<String> NAIL_SPECIALTIES =
      List.of(
          "Diseños y nail art",
          "Semipermanente",
          "Acrílicas y esculpidas",
          "Pedicura spa",
          "Manicura rusa");

  private static final List<Map.Entry<Integer, String>> NAIL_REVIEW_TEXTS =
      List.of(
          Map.entry(5, "Me encantó el diseño, quedó igualito a la foto que llevé."),
          Map.entry(5, "El semipermanente me duró tres semanas perfecto. ¡Pura vida!"),
          Map.entry(4, "Muy buen trabajo, solo que esperé un poquito para que me atendieran."),
          Map.entry(5, "La pedicura spa es otro nivel, salí renovada."),
          Map.entry(5, "Súper higiénico, abren las herramientas en frente de una."),
          Map.entry(4, "Buen precio y buena atención."),
          Map.entry(3, "Bonito el resultado, pero se tardaron más de lo que decía la cita."),
          Map.entry(5, "Muy detallista, sabe lo que hace."),
          Map.entry(4, "Reservé por la app y me atendieron a la hora exacta."),
          Map.entry(5, "Las mejores acrílicas de la zona, sin duda."));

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

  private static final Map<String, CategoryKit> KITS =
      Map.of(
          "barberia",
          new CategoryKit(
              SERVICES,
              SPECIALTIES,
              REVIEW_TEXTS,
              List.of("Fachada", "Sillones", "Zona de espera", "Trabajo terminado"),
              "Barbero"),
          "unas",
          new CategoryKit(
              NAIL_SERVICES,
              NAIL_SPECIALTIES,
              NAIL_REVIEW_TEXTS,
              List.of("Fachada", "Estaciones de manicura", "Zona de pedicura", "Trabajo terminado"),
              "Manicurista"));

  @Override
  public void run(ApplicationArguments args) {
    String password = properties.demo().password();
    if (password == null || password.isBlank()) {
      log.warn("deuna.demo.password vacío: no se cargan datos de demostración.");
      return;
    }
    if (users.count() > 0) {
      // Base de demostración de una versión anterior: se agregan solo los salones de uñas.
      boolean hasNails =
          jdbc.sql("SELECT count(*) FROM businesses WHERE category_slug = 'unas'")
                  .query(Long.class)
                  .single()
              > 0;
      if (!hasNails && users.findByEmail("cliente01" + DEMO_DOMAIN).isPresent()) {
        tx.executeWithoutResult(status -> seedNailsInto(passwordEncoder.encode(password)));
        log.info("Datos de demostración: se agregaron {} salones de uñas.", NAIL_SHOPS.size());
      } else {
        log.info("Datos de demostración ya cargados; no se vuelven a crear.");
      }
      return;
    }
    tx.executeWithoutResult(status -> seed(passwordEncoder.encode(password)));
    log.info(
        "Datos de demostración cargados: {} barberías y {} salones de uñas ficticios. Cliente: cliente{}  Dueño: dueno.la-esquina{}  Admin: admin{}",
        SHOPS.size(),
        NAIL_SHOPS.size(),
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
      businessIds.add(
          seedShop(SHOPS.get(shopIndex), shopIndex, passwordHash, reviewers, demoCustomer, today, now));
    }
    List<UUID> nailIds = new ArrayList<>();
    for (int i = 0; i < NAIL_SHOPS.size(); i++) {
      nailIds.add(
          seedShop(
              NAIL_SHOPS.get(i), SHOPS.size() + i, passwordHash, reviewers, demoCustomer, today, now));
    }
    // La promoción de fundadoras es para las 5 primeras barberías; los salones de uñas pagan la
    // comisión normal, así el panel muestra ambos casos.
    seedPromotionAndCommissions(businessIds, today, now);
  }

  /** Crea un negocio ficticio completo (dueño, horario, fotos, servicios, equipo, citas). */
  private UUID seedShop(
      ShopSeed shop,
      int shopIndex,
      String passwordHash,
      List<User> reviewers,
      User demoCustomer,
      LocalDate today,
      Instant now) {
    CategoryKit kit = KITS.get(shop.category());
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
            shop.category(),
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

    List<BusinessHours> week = new ArrayList<>();
    for (int day = 1; day <= 5; day++) {
      week.add(new BusinessHours(business.getId(), day, 9 * 60, 19 * 60));
    }
    week.add(new BusinessHours(business.getId(), 6, 8 * 60, 17 * 60));
    if (shop.opensSunday()) {
      week.add(new BusinessHours(business.getId(), 7, 9 * 60, 14 * 60));
    }
    hours.saveAll(week);

    List<String> captions = kit.photoCaptions();
    for (int p = 0; p < captions.size(); p++) {
      photos.save(new BusinessPhoto(business.getId(), null, captions.get(p), p));
    }

    List<ServiceOffering> shopServices = new ArrayList<>();
    for (int s = 0; s < kit.services().size(); s++) {
      ServiceSeed seed = kit.services().get(s);
      long price = Math.round(seed.basePrice() * shop.priceFactor() / 500.0) * 500;
      var offering =
          new ServiceOffering(
              business.getId(), seed.name(), seed.description(), seed.minutes(), price, s, now);
      offering.setKind(seed.kind());
      shopServices.add(services.save(offering));
    }

    List<StaffMember> team = new ArrayList<>();
    for (int m = 0; m < shop.staffNames().size(); m++) {
      String specialty = kit.specialties().get((shopIndex + m) % kit.specialties().size());
      team.add(
          staff.save(
              new StaffMember(
                  business.getId(),
                  shop.staffNames().get(m),
                  specialty,
                  kit.staffTitle()
                      + " de "
                      + shop.name()
                      + ". Especialidad: "
                      + specialty.toLowerCase()
                      + ".",
                  m,
                  now)));
    }

    seedHistory(business, shopIndex, shopServices, team, reviewers, kit, today, now);
    seedUpcoming(business, shopIndex, shopServices, team, reviewers, week, today, now);

    if (shopIndex == 0 && demoCustomer != null) {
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
    return business.getId();
  }

  /** Agrega los salones de uñas a una base de demostración creada antes de que existieran. */
  private void seedNailsInto(String passwordHash) {
    Instant now = clock.instant();
    LocalDate today = LocalDate.now(clock.withZone(TimeConfig.COSTA_RICA));
    List<User> reviewers = new ArrayList<>();
    for (int i = 0; i < REVIEWERS.size(); i++) {
      users.findByEmail("cliente%02d%s".formatted(i + 1, DEMO_DOMAIN)).ifPresent(reviewers::add);
    }
    List<UUID> ids = new ArrayList<>();
    for (int i = 0; i < NAIL_SHOPS.size(); i++) {
      ids.add(seedShop(NAIL_SHOPS.get(i), SHOPS.size() + i, passwordHash, reviewers, null, today, now));
    }
    bookings.flush();
    bookings.findAll().stream()
        .filter(b -> ids.contains(b.getBusinessId()) && b.getStatus() == BookingStatus.COMPLETED)
        .sorted(java.util.Comparator.comparing(Booking::getStartsAt))
        .forEach(commissions::settle);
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
      CategoryKit kit,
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
      var text = kit.reviewTexts().get((k * 3 + shopIndex) % kit.reviewTexts().size());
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
