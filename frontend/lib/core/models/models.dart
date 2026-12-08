/// Modelos que espejan las respuestas de la API de DEUNA.
///
/// Dinero: siempre `int` en colones (nunca `double`). Fechas: instantes UTC de la API; se
/// muestran en hora de Costa Rica con `core/format/formatters.dart`.
library;

import 'category_terms.dart';

export 'category_terms.dart';

typedef Json = Map<String, dynamic>;

DateTime _instant(Object? v) => DateTime.parse(v as String).toUtc();
DateTime? _instantOrNull(Object? v) => v == null ? null : _instant(v);
double? _double(Object? v) => (v as num?)?.toDouble();
int _int(Object? v) => (v as num).toInt();
List<T> _list<T>(Object? v, T Function(Json) f) =>
    ((v as List?) ?? const []).map((e) => f(e as Json)).toList();

enum Role { customer, businessOwner, staff, admin }

Role _role(String v) => switch (v) {
  'BUSINESS_OWNER' => Role.businessOwner,
  'STAFF' => Role.staff,
  'ADMIN' => Role.admin,
  _ => Role.customer,
};

class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.phone,
    required this.role,
    required this.businessId,
    this.emailVerified = true,
    this.pendingBusinessTerms = false,
  });

  factory AppUser.fromJson(Json j) => AppUser(
    id: j['id'] as String,
    email: j['email'] as String,
    fullName: j['fullName'] as String,
    phone: j['phone'] as String?,
    role: _role(j['role'] as String),
    businessId: j['businessId'] as String?,
    emailVerified: (j['emailVerified'] as bool?) ?? true,
    pendingBusinessTerms: (j['pendingBusinessTerms'] as bool?) ?? false,
  );

  final String id;
  final String email;
  final String fullName;
  final String? phone;
  final Role role;
  final String? businessId;
  final bool emailVerified;

  /// Dueño que todavía no aceptó la versión vigente de los Términos para establecimientos.
  final bool pendingBusinessTerms;

  bool get isOwner => role == Role.businessOwner;
  bool get isAdmin => role == Role.admin;
  String get firstName => fullName.split(' ').first;
}

class AppInfo {
  const AppInfo({
    required this.demoMode,
    required this.holdMinutes,
    required this.maxDaysAhead,
    this.legal = const LegalInfo(),
  });

  factory AppInfo.fromJson(Json j) => AppInfo(
    demoMode: j['demoMode'] as bool,
    holdMinutes: _int(j['holdMinutes']),
    maxDaysAhead: _int(j['maxDaysAhead']),
    legal: j['legal'] is Map ? LegalInfo.fromJson(j['legal'] as Json) : const LegalInfo(),
  );

  final bool demoMode;
  final int holdMinutes;
  final int maxDaysAhead;
  final LegalInfo legal;
}

/// Titular de DEUNA para los textos legales. Vacío = pendiente de publicar.
class LegalInfo {
  const LegalInfo({
    this.holderName = '',
    this.holderId = '',
    this.address = '',
    this.contactEmail = '',
    this.termsVersion = '',
  });

  factory LegalInfo.fromJson(Json j) => LegalInfo(
    holderName: (j['holderName'] as String?) ?? '',
    holderId: (j['holderId'] as String?) ?? '',
    address: (j['address'] as String?) ?? '',
    contactEmail: (j['contactEmail'] as String?) ?? '',
    termsVersion: (j['termsVersion'] as String?) ?? '',
  );

  final String holderName;
  final String holderId;
  final String address;
  final String contactEmail;
  final String termsVersion;
}

class Category {
  const Category({
    required this.slug,
    required this.name,
    required this.icon,
    required this.active,
  });

  factory Category.fromJson(Json j) => Category(
    slug: j['slug'] as String,
    name: j['name'] as String,
    icon: j['icon'] as String,
    active: j['active'] as bool,
  );

  final String slug;
  final String name;
  final String icon;
  final bool active;
}

class BusinessSummary {
  /// Categoría del negocio (`barberia`, `unas`…).
  final String categorySlug;

  /// Palabras e ícono de la categoría ("barbero" o "manicurista"…).
  CategoryTerms get terms => CategoryTerms.of(categorySlug);

  const BusinessSummary({
    this.categorySlug = 'barberia',
    required this.id,
    required this.name,
    required this.address,
    required this.district,
    required this.canton,
    required this.latitude,
    required this.longitude,
    required this.distanceKm,
    required this.ratingAverage,
    required this.ratingCount,
    required this.minPriceCrc,
    required this.accentHue,
    required this.openNow,
    required this.todayCloseMinute,
  });

  factory BusinessSummary.fromJson(Json j) => BusinessSummary(
    categorySlug: (j['categorySlug'] as String?) ?? 'barberia',
    id: j['id'] as String,
    name: j['name'] as String,
    address: j['address'] as String,
    district: j['district'] as String?,
    canton: j['canton'] as String?,
    latitude: _double(j['latitude'])!,
    longitude: _double(j['longitude'])!,
    distanceKm: _double(j['distanceKm']),
    ratingAverage: _double(j['ratingAverage']),
    ratingCount: _int(j['ratingCount']),
    minPriceCrc: (j['minPriceCrc'] as num?)?.toInt(),
    accentHue: _int(j['accentHue']),
    openNow: j['openNow'] as bool,
    todayCloseMinute: (j['todayCloseMinute'] as num?)?.toInt(),
  );

  final String id;
  final String name;
  final String address;
  final String? district;
  final String? canton;
  final double latitude;
  final double longitude;
  final double? distanceKm;
  final double? ratingAverage;
  final int ratingCount;
  final int? minPriceCrc;
  final int accentHue;
  final bool openNow;
  final int? todayCloseMinute;

  String get area => [district, canton].whereType<String>().toSet().join(', ');
}

class Photo {
  const Photo({required this.id, required this.url, required this.caption});

  factory Photo.fromJson(Json j) =>
      Photo(id: j['id'] as String, url: j['url'] as String?, caption: j['caption'] as String);

  final String id;

  /// Nula mientras no exista el almacenamiento de imágenes (pendiente).
  final String? url;
  final String caption;
}

class OpeningHours {
  const OpeningHours({
    required this.dayOfWeek,
    required this.openMinute,
    required this.closeMinute,
  });

  factory OpeningHours.fromJson(Json j) => OpeningHours(
    dayOfWeek: _int(j['dayOfWeek']),
    openMinute: _int(j['openMinute']),
    closeMinute: _int(j['closeMinute']),
  );

  final int dayOfWeek;
  final int openMinute;
  final int closeMinute;

  Json toJson() => {'dayOfWeek': dayOfWeek, 'openMinute': openMinute, 'closeMinute': closeMinute};
}

class ServiceItem {
  const ServiceItem({
    required this.id,
    required this.name,
    required this.description,
    required this.durationMinutes,
    required this.priceCrc,
    this.active = true,
    this.kind = ServiceKind.otro,
  });

  factory ServiceItem.fromJson(Json j) => ServiceItem(
    id: j['id'] as String,
    name: j['name'] as String,
    description: j['description'] as String?,
    durationMinutes: _int(j['durationMinutes']),
    priceCrc: _int(j['priceCrc']),
    active: (j['active'] as bool?) ?? true,
    kind: ServiceKind.parse(j['kind'] as String?),
  );

  final String id;
  final String name;
  final String? description;
  final int durationMinutes;
  final int priceCrc;
  final bool active;
  final ServiceKind kind;
}

/// Tipo de servicio común entre negocios de una categoría (para comparar y para "De una").
/// Debe coincidir con `ServiceKind` de la API; cada tipo pertenece a una categoría.
enum ServiceKind {
  corte('CORTE', 'Corte', 'barberia'),
  fade('FADE', 'Fade', 'barberia'),
  corteBarba('CORTE_BARBA', 'Corte + barba', 'barberia'),
  barba('BARBA', 'Barba', 'barberia'),
  nino('NINO', 'Niño', 'barberia'),
  manicura('MANICURA', 'Manicura', 'unas'),
  semipermanente('SEMIPERMANENTE', 'Semipermanente', 'unas'),
  acrilicas('ACRILICAS', 'Acrílicas', 'unas'),
  pedicura('PEDICURA', 'Pedicura', 'unas'),
  maniPedi('MANI_PEDI', 'Mani + pedi', 'unas'),
  otro('OTRO', 'Otro', null);

  const ServiceKind(this.api, this.label, this.categorySlug);

  final String api;
  final String label;

  /// Categoría a la que pertenece; null = cualquiera.
  final String? categorySlug;

  static ServiceKind parse(String? value) =>
      ServiceKind.values.firstWhere((k) => k.api == value, orElse: () => ServiceKind.otro);
}

class StaffItem {
  const StaffItem({
    required this.id,
    required this.displayName,
    required this.specialty,
    required this.bio,
    this.ratingAverage,
    this.ratingCount = 0,
    this.active = true,
  });

  factory StaffItem.fromJson(Json j) => StaffItem(
    id: j['id'] as String,
    displayName: j['displayName'] as String,
    specialty: j['specialty'] as String?,
    bio: j['bio'] as String?,
    ratingAverage: _double(j['ratingAverage']),
    ratingCount: (j['ratingCount'] as num?)?.toInt() ?? 0,
    active: (j['active'] as bool?) ?? true,
  );

  final String id;
  final String displayName;
  final String? specialty;
  final String? bio;
  final double? ratingAverage;
  final int ratingCount;
  final bool active;
}

class Review {
  const Review({
    required this.id,
    required this.rating,
    required this.comment,
    required this.authorName,
    required this.staffName,
    required this.serviceName,
    required this.createdAt,
    required this.verified,
  });

  factory Review.fromJson(Json j) => Review(
    id: j['id'] as String,
    rating: _int(j['rating']),
    comment: j['comment'] as String?,
    authorName: j['authorName'] as String,
    staffName: j['staffName'] as String,
    serviceName: j['serviceName'] as String,
    createdAt: _instant(j['createdAt']),
    verified: j['verified'] as bool,
  );

  final String id;
  final int rating;
  final String? comment;
  final String authorName;
  final String staffName;
  final String serviceName;
  final DateTime createdAt;
  final bool verified;
}

class ReviewPage {
  const ReviewPage({
    required this.items,
    required this.totalElements,
    required this.average,
    required this.distribution,
  });

  factory ReviewPage.fromJson(Json j) => ReviewPage(
    items: _list(j['items'], Review.fromJson),
    totalElements: _int(j['totalElements']),
    average: _double(j['average']),
    distribution: {
      for (final e in ((j['distribution'] as Map?) ?? const {}).entries)
        int.parse(e.key.toString()): _int(e.value),
    },
  );

  final List<Review> items;
  final int totalElements;
  final double? average;
  final Map<int, int> distribution;
}

class BusinessDetail {
  /// Categoría del negocio (`barberia`, `unas`…).
  final String categorySlug;

  /// Palabras e ícono de la categoría ("barbero" o "manicurista"…).
  CategoryTerms get terms => CategoryTerms.of(categorySlug);

  const BusinessDetail({
    this.categorySlug = 'barberia',
    required this.id,
    required this.name,
    required this.description,
    required this.phone,
    required this.address,
    required this.district,
    required this.canton,
    required this.province,
    required this.latitude,
    required this.longitude,
    required this.ratingAverage,
    required this.ratingCount,
    required this.accentHue,
    required this.openNow,
    required this.photos,
    required this.hours,
    required this.services,
    required this.staff,
    required this.recentReviews,
  });

  factory BusinessDetail.fromJson(Json j) => BusinessDetail(
    categorySlug: (j['categorySlug'] as String?) ?? 'barberia',
    id: j['id'] as String,
    name: j['name'] as String,
    description: j['description'] as String?,
    phone: j['phone'] as String?,
    address: j['address'] as String,
    district: j['district'] as String?,
    canton: j['canton'] as String?,
    province: j['province'] as String?,
    latitude: _double(j['latitude'])!,
    longitude: _double(j['longitude'])!,
    ratingAverage: _double(j['ratingAverage']),
    ratingCount: _int(j['ratingCount']),
    accentHue: _int(j['accentHue']),
    openNow: j['openNow'] as bool,
    photos: _list(j['photos'], Photo.fromJson),
    hours: _list(j['hours'], OpeningHours.fromJson),
    services: _list(j['services'], ServiceItem.fromJson),
    staff: _list(j['staff'], StaffItem.fromJson),
    recentReviews: _list(j['recentReviews'], Review.fromJson),
  );

  final String id;
  final String name;
  final String? description;
  final String? phone;
  final String address;
  final String? district;
  final String? canton;
  final String? province;
  final double latitude;
  final double longitude;
  final double? ratingAverage;
  final int ratingCount;
  final int accentHue;
  final bool openNow;
  final List<Photo> photos;
  final List<OpeningHours> hours;
  final List<ServiceItem> services;
  final List<StaffItem> staff;
  final List<Review> recentReviews;

  String get fullAddress =>
      [address, district, canton, province].whereType<String>().toSet().join(', ');

  OpeningHours? hoursFor(int isoDay) {
    for (final h in hours) {
      if (h.dayOfWeek == isoDay) return h;
    }
    return null;
  }
}

class Slot {
  const Slot({
    required this.startsAt,
    required this.endsAt,
    required this.time,
    required this.staffIds,
  });

  factory Slot.fromJson(Json j) => Slot(
    startsAt: _instant(j['startsAt']),
    endsAt: _instant(j['endsAt']),
    time: j['time'] as String,
    staffIds: ((j['staffIds'] as List?) ?? const []).cast<String>(),
  );

  final DateTime startsAt;
  final DateTime endsAt;
  final String time;
  final List<String> staffIds;
}

class Availability {
  const Availability({required this.open, required this.slots});

  factory Availability.fromJson(Json j) =>
      Availability(open: j['open'] as bool, slots: _list(j['slots'], Slot.fromJson));

  final bool open;
  final List<Slot> slots;
}

enum BookingStatus { held, pending, confirmed, completed, cancelled, rejected, expired, noShow }

BookingStatus _status(String v) => v == 'NO_SHOW'
    ? BookingStatus.noShow
    : BookingStatus.values.firstWhere(
        (s) => s.name.toUpperCase() == v,
        orElse: () => BookingStatus.expired,
      );

extension BookingStatusLabel on BookingStatus {
  String get label => switch (this) {
    BookingStatus.held => 'Apartada',
    BookingStatus.pending => 'Por confirmar',
    BookingStatus.confirmed => 'Confirmada',
    BookingStatus.completed => 'Completada',
    BookingStatus.cancelled => 'Cancelada',
    BookingStatus.rejected => 'Rechazada',
    BookingStatus.expired => 'Vencida',
    BookingStatus.noShow => 'No llegó',
  };

  bool get isUpcoming =>
      this == BookingStatus.held ||
      this == BookingStatus.pending ||
      this == BookingStatus.confirmed;
}

class Booking {
  /// Categoría del negocio (`barberia`, `unas`…).
  final String categorySlug;

  /// Palabras e ícono de la categoría ("barbero" o "manicurista"…).
  CategoryTerms get terms => CategoryTerms.of(categorySlug);

  const Booking({
    this.categorySlug = 'barberia',
    required this.id,
    required this.status,
    required this.businessId,
    required this.businessName,
    required this.businessAddress,
    required this.accentHue,
    required this.staffId,
    required this.staffName,
    required this.serviceName,
    required this.priceCrc,
    required this.durationMinutes,
    required this.startsAt,
    required this.endsAt,
    required this.holdExpiresAt,
    required this.notes,
    required this.canCancel,
    required this.canReview,
    required this.reviewed,
    required this.serverTime,
    this.canConfirmAttendance = false,
    this.attendanceConfirmed = false,
  });

  factory Booking.fromJson(Json j) => Booking(
    categorySlug: (j['categorySlug'] as String?) ?? 'barberia',
    id: j['id'] as String,
    status: _status(j['status'] as String),
    businessId: j['businessId'] as String,
    businessName: j['businessName'] as String,
    businessAddress: j['businessAddress'] as String,
    accentHue: _int(j['accentHue']),
    staffId: j['staffId'] as String,
    staffName: j['staffName'] as String,
    serviceName: j['serviceName'] as String,
    priceCrc: _int(j['priceCrc']),
    durationMinutes: _int(j['durationMinutes']),
    startsAt: _instant(j['startsAt']),
    endsAt: _instant(j['endsAt']),
    holdExpiresAt: _instantOrNull(j['holdExpiresAt']),
    notes: j['notes'] as String?,
    canCancel: j['canCancel'] as bool,
    canReview: j['canReview'] as bool,
    reviewed: j['reviewed'] as bool,
    serverTime: _instant(j['serverTime']),
    canConfirmAttendance: (j['canConfirmAttendance'] as bool?) ?? false,
    attendanceConfirmed: (j['attendanceConfirmed'] as bool?) ?? false,
  );

  final String id;
  final BookingStatus status;
  final String businessId;
  final String businessName;
  final String businessAddress;
  final int accentHue;
  final String staffId;
  final String staffName;
  final String serviceName;
  final int priceCrc;
  final int durationMinutes;
  final DateTime startsAt;
  final DateTime endsAt;
  final DateTime? holdExpiresAt;
  final String? notes;
  final bool canCancel;
  final bool canReview;
  final bool reviewed;
  final bool canConfirmAttendance;
  final bool attendanceConfirmed;

  /// Hora del servidor al responder: el contador de la retención se calcula contra ella,
  /// no contra el reloj del teléfono (que puede estar desfasado).
  final DateTime serverTime;
}

// ---------- Panel del negocio ----------

class OwnerBusiness {
  /// Categoría del negocio (`barberia`, `unas`…).
  final String categorySlug;

  /// Palabras e ícono de la categoría ("barbero" o "manicurista"…).
  CategoryTerms get terms => CategoryTerms.of(categorySlug);

  const OwnerBusiness({
    this.categorySlug = 'barberia',
    required this.id,
    required this.name,
    required this.status,
    required this.description,
    required this.phone,
    required this.address,
    required this.district,
    required this.canton,
    required this.province,
    required this.latitude,
    required this.longitude,
    required this.ratingAverage,
    required this.ratingCount,
    required this.accentHue,
    required this.hours,
    required this.services,
    required this.staff,
    required this.photos,
  });

  factory OwnerBusiness.fromJson(Json j) => OwnerBusiness(
    categorySlug: (j['categorySlug'] as String?) ?? 'barberia',
    id: j['id'] as String,
    name: j['name'] as String,
    status: j['status'] as String,
    description: j['description'] as String?,
    phone: j['phone'] as String?,
    address: j['address'] as String,
    district: j['district'] as String?,
    canton: j['canton'] as String?,
    province: j['province'] as String?,
    latitude: _double(j['latitude'])!,
    longitude: _double(j['longitude'])!,
    ratingAverage: _double(j['ratingAverage']),
    ratingCount: _int(j['ratingCount']),
    accentHue: _int(j['accentHue']),
    hours: _list(j['hours'], OpeningHours.fromJson),
    services: _list(j['services'], ServiceItem.fromJson),
    staff: _list(j['staff'], StaffItem.fromJson),
    photos: _list(j['photos'], Photo.fromJson),
  );

  final String id;
  final String name;
  final String status;
  final String? description;
  final String? phone;
  final String address;
  final String? district;
  final String? canton;
  final String? province;
  final double latitude;
  final double longitude;
  final double? ratingAverage;
  final int ratingCount;
  final int accentHue;
  final List<OpeningHours> hours;
  final List<ServiceItem> services;
  final List<StaffItem> staff;
  final List<Photo> photos;
}

class OwnerBooking {
  const OwnerBooking({
    required this.id,
    required this.status,
    required this.customerName,
    required this.customerPhone,
    required this.staffId,
    required this.staffName,
    required this.serviceName,
    required this.priceCrc,
    required this.durationMinutes,
    required this.startsAt,
    required this.endsAt,
    required this.holdExpiresAt,
    required this.notes,
    this.attendanceConfirmed = false,
    this.customerNoShows = 0,
    this.commissionCrc,
    this.subsidized = false,
  });

  factory OwnerBooking.fromJson(Json j) => OwnerBooking(
    id: j['id'] as String,
    status: _status(j['status'] as String),
    customerName: j['customerName'] as String,
    customerPhone: j['customerPhone'] as String?,
    staffId: j['staffId'] as String,
    staffName: j['staffName'] as String,
    serviceName: j['serviceName'] as String,
    priceCrc: _int(j['priceCrc']),
    durationMinutes: _int(j['durationMinutes']),
    startsAt: _instant(j['startsAt']),
    endsAt: _instant(j['endsAt']),
    holdExpiresAt: _instantOrNull(j['holdExpiresAt']),
    notes: j['notes'] as String?,
    attendanceConfirmed: (j['attendanceConfirmed'] as bool?) ?? false,
    customerNoShows: (j['customerNoShows'] as num?)?.toInt() ?? 0,
    commissionCrc: (j['commissionCrc'] as num?)?.toInt(),
    subsidized: (j['subsidized'] as bool?) ?? false,
  );

  final bool attendanceConfirmed;
  final int customerNoShows;
  final int? commissionCrc;
  final bool subsidized;
  final String id;
  final BookingStatus status;
  final String customerName;
  final String? customerPhone;
  final String staffId;
  final String staffName;
  final String serviceName;
  final int priceCrc;
  final int durationMinutes;
  final DateTime startsAt;
  final DateTime endsAt;
  final DateTime? holdExpiresAt;
  final String? notes;
}

class OwnerStats {
  const OwnerStats({
    required this.todayBookings,
    required this.pendingRequests,
    required this.next7DaysBookings,
    required this.monthCompleted,
    required this.monthRevenueCrc,
    required this.commissionBasisPoints,
    required this.monthCommissionCrc,
    required this.ratingAverage,
    required this.ratingCount,
    this.monthSubsidized = 0,
    this.monthSubsidyCrc = 0,
    this.monthNoShows = 0,
  });

  factory OwnerStats.fromJson(Json j) => OwnerStats(
    todayBookings: _int(j['todayBookings']),
    pendingRequests: _int(j['pendingRequests']),
    next7DaysBookings: _int(j['next7DaysBookings']),
    monthCompleted: _int(j['monthCompleted']),
    monthRevenueCrc: _int(j['monthRevenueCrc']),
    commissionBasisPoints: _int(j['commissionBasisPoints']),
    monthCommissionCrc: _int(j['monthCommissionCrc']),
    ratingAverage: _double(j['ratingAverage']),
    ratingCount: _int(j['ratingCount']),
    monthSubsidized: (j['monthSubsidized'] as num?)?.toInt() ?? 0,
    monthSubsidyCrc: (j['monthSubsidyCrc'] as num?)?.toInt() ?? 0,
    monthNoShows: (j['monthNoShows'] as num?)?.toInt() ?? 0,
  );

  final int monthSubsidized;
  final int monthSubsidyCrc;
  final int monthNoShows;
  final int todayBookings;
  final int pendingRequests;
  final int next7DaysBookings;
  final int monthCompleted;
  final int monthRevenueCrc;
  final int commissionBasisPoints;
  final int monthCommissionCrc;
  final double? ratingAverage;
  final int ratingCount;
}

// ---------- Agendar distinto ----------

/// Un espacio de "De una": el más próximo de una barbería cercana.
class QuickSlot {
  const QuickSlot({
    required this.businessId,
    required this.businessName,
    required this.accentHue,
    required this.distanceKm,
    required this.ratingAverage,
    required this.ratingCount,
    required this.serviceId,
    required this.serviceName,
    required this.priceCrc,
    required this.durationMinutes,
    required this.startsAt,
  });

  factory QuickSlot.fromJson(Json j) => QuickSlot(
    businessId: j['businessId'] as String,
    businessName: j['businessName'] as String,
    accentHue: _int(j['accentHue']),
    distanceKm: _double(j['distanceKm']),
    ratingAverage: _double(j['ratingAverage']),
    ratingCount: _int(j['ratingCount']),
    serviceId: j['serviceId'] as String,
    serviceName: j['serviceName'] as String,
    priceCrc: _int(j['priceCrc']),
    durationMinutes: _int(j['durationMinutes']),
    startsAt: _instant(j['startsAt']),
  );

  final String businessId;
  final String businessName;
  final int accentHue;
  final double? distanceKm;
  final double? ratingAverage;
  final int ratingCount;
  final String serviceId;
  final String serviceName;
  final int priceCrc;
  final int durationMinutes;
  final DateTime startsAt;
}

/// Sugerencia para repetir el último corte.
class RebookSuggestion {
  const RebookSuggestion({
    required this.businessId,
    required this.businessName,
    required this.accentHue,
    required this.serviceId,
    required this.serviceName,
    required this.priceCrc,
    required this.staffId,
    required this.staffName,
    required this.sameStaff,
    required this.everyDays,
    required this.startsAt,
  });

  factory RebookSuggestion.fromJson(Json j) => RebookSuggestion(
    businessId: j['businessId'] as String,
    businessName: j['businessName'] as String,
    accentHue: _int(j['accentHue']),
    serviceId: j['serviceId'] as String,
    serviceName: j['serviceName'] as String,
    priceCrc: _int(j['priceCrc']),
    staffId: j['staffId'] as String?,
    staffName: j['staffName'] as String?,
    sameStaff: j['sameStaff'] as bool,
    everyDays: _int(j['everyDays']),
    startsAt: _instant(j['startsAt']),
  );

  final String businessId;
  final String businessName;
  final int accentHue;
  final String serviceId;
  final String serviceName;
  final int priceCrc;
  final String? staffId;
  final String? staffName;
  final bool sameStaff;
  final int everyDays;
  final DateTime startsAt;
}

class WaitlistEntry {
  const WaitlistEntry({
    required this.id,
    required this.businessId,
    required this.businessName,
    required this.serviceName,
    required this.staffName,
    required this.day,
    required this.fromMinute,
    required this.toMinute,
    required this.notified,
  });

  factory WaitlistEntry.fromJson(Json j) => WaitlistEntry(
    id: j['id'] as String,
    businessId: j['businessId'] as String,
    businessName: j['businessName'] as String,
    serviceName: j['serviceName'] as String,
    staffName: j['staffName'] as String?,
    day: DateTime.parse(j['day'] as String),
    fromMinute: _int(j['fromMinute']),
    toMinute: _int(j['toMinute']),
    notified: j['status'] == 'NOTIFIED',
  );

  final String id;
  final String businessId;
  final String businessName;
  final String serviceName;
  final String? staffName;
  final DateTime day;
  final int fromMinute;
  final int toMinute;
  final bool notified;
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.link,
    required this.read,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Json j) => AppNotification(
    id: j['id'] as String,
    type: j['type'] as String,
    title: j['title'] as String,
    body: j['body'] as String,
    link: j['link'] as String?,
    read: j['read'] as bool,
    createdAt: _instant(j['createdAt']),
  );

  final String id;
  final String type;
  final String title;
  final String body;
  final String? link;
  final bool read;
  final DateTime createdAt;
}

// ---------- Administración ----------

class AdminOverview {
  const AdminOverview({
    required this.usersByRole,
    required this.businessesByStatus,
    required this.monthBookingsByStatus,
    required this.monthRevenueCrc,
    required this.monthCommissionCrc,
    required this.monthSubsidyCrc,
    required this.monthSubsidized,
    required this.newCustomersThisMonth,
  });

  factory AdminOverview.fromJson(Json j) {
    Map<String, int> counts(Object? v) => {
      for (final e in ((v as Map?) ?? const {}).entries) e.key.toString(): _int(e.value),
    };
    return AdminOverview(
      usersByRole: counts(j['usersByRole']),
      businessesByStatus: counts(j['businessesByStatus']),
      monthBookingsByStatus: counts(j['monthBookingsByStatus']),
      monthRevenueCrc: _int(j['monthRevenueCrc']),
      monthCommissionCrc: _int(j['monthCommissionCrc']),
      monthSubsidyCrc: _int(j['monthSubsidyCrc']),
      monthSubsidized: _int(j['monthSubsidized']),
      newCustomersThisMonth: _int(j['newCustomersThisMonth']),
    );
  }

  final Map<String, int> usersByRole;
  final Map<String, int> businessesByStatus;
  final Map<String, int> monthBookingsByStatus;
  final int monthRevenueCrc;
  final int monthCommissionCrc;
  final int monthSubsidyCrc;
  final int monthSubsidized;
  final int newCustomersThisMonth;
}

class AdminBusiness {
  /// Categoría del negocio (`barberia`, `unas`…).
  final String categorySlug;

  /// Palabras e ícono de la categoría ("barbero" o "manicurista"…).
  CategoryTerms get terms => CategoryTerms.of(categorySlug);

  const AdminBusiness({
    this.categorySlug = 'barberia',
    required this.id,
    required this.name,
    required this.status,
    required this.area,
    required this.ownerName,
    required this.ownerEmail,
    required this.ratingAverage,
    required this.ratingCount,
    required this.monthCompleted,
    required this.inPromotion,
  });

  factory AdminBusiness.fromJson(Json j) => AdminBusiness(
    categorySlug: (j['categorySlug'] as String?) ?? 'barberia',
    id: j['id'] as String,
    name: j['name'] as String,
    status: j['status'] as String,
    area: (j['area'] as String?) ?? '',
    ownerName: j['ownerName'] as String,
    ownerEmail: j['ownerEmail'] as String,
    ratingAverage: _double(j['ratingAverage']),
    ratingCount: _int(j['ratingCount']),
    monthCompleted: _int(j['monthCompleted']),
    inPromotion: j['inPromotion'] as bool,
  );

  final String id;
  final String name;
  final String status;
  final String area;
  final String ownerName;
  final String ownerEmail;
  final double? ratingAverage;
  final int ratingCount;
  final int monthCompleted;
  final bool inPromotion;
}

class AdminUser {
  const AdminUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    required this.emailVerified,
    required this.createdAt,
  });

  factory AdminUser.fromJson(Json j) => AdminUser(
    id: j['id'] as String,
    fullName: j['fullName'] as String,
    email: j['email'] as String,
    role: j['role'] as String,
    emailVerified: j['emailVerified'] as bool,
    createdAt: _instant(j['createdAt']),
  );

  final String id;
  final String fullName;
  final String email;
  final String role;
  final bool emailVerified;
  final DateTime createdAt;
}

class AdminBooking {
  const AdminBooking({
    required this.id,
    required this.status,
    required this.businessName,
    required this.customerName,
    required this.serviceName,
    required this.priceCrc,
    required this.commissionCrc,
    required this.subsidized,
    required this.startsAt,
  });

  factory AdminBooking.fromJson(Json j) => AdminBooking(
    id: j['id'] as String,
    status: _status(j['status'] as String),
    businessName: j['businessName'] as String,
    customerName: j['customerName'] as String,
    serviceName: j['serviceName'] as String,
    priceCrc: _int(j['priceCrc']),
    commissionCrc: (j['commissionCrc'] as num?)?.toInt(),
    subsidized: j['subsidized'] as bool,
    startsAt: _instant(j['startsAt']),
  );

  final String id;
  final BookingStatus status;
  final String businessName;
  final String customerName;
  final String serviceName;
  final int priceCrc;
  final int? commissionCrc;
  final bool subsidized;
  final DateTime startsAt;
}

class Promotion {
  const Promotion({
    required this.id,
    required this.name,
    required this.active,
    required this.startsOn,
    required this.endsOn,
    required this.maxBusinesses,
    required this.maxPerBusinessMonth,
    required this.maxPerMonth,
    required this.maxTotal,
    required this.subsidyBudgetCrc,
    required this.launchBudgetCrc,
    required this.subsidizedThisMonth,
    required this.subsidizedTotal,
    required this.subsidySpentCrc,
    required this.subsidyRemainingCrc,
    required this.businesses,
  });

  factory Promotion.fromJson(Json j) => Promotion(
    id: j['id'] as String,
    name: j['name'] as String,
    active: j['active'] as bool,
    startsOn: DateTime.parse(j['startsOn'] as String),
    endsOn: DateTime.parse(j['endsOn'] as String),
    maxBusinesses: _int(j['maxBusinesses']),
    maxPerBusinessMonth: _int(j['maxPerBusinessMonth']),
    maxPerMonth: _int(j['maxPerMonth']),
    maxTotal: _int(j['maxTotal']),
    subsidyBudgetCrc: _int(j['subsidyBudgetCrc']),
    launchBudgetCrc: _int(j['launchBudgetCrc']),
    subsidizedThisMonth: _int(j['subsidizedThisMonth']),
    subsidizedTotal: _int(j['subsidizedTotal']),
    subsidySpentCrc: _int(j['subsidySpentCrc']),
    subsidyRemainingCrc: _int(j['subsidyRemainingCrc']),
    businesses: _list(j['businesses'], (b) => (id: b['id'] as String, name: b['name'] as String)),
  );

  final String id;
  final String name;
  final bool active;
  final DateTime startsOn;
  final DateTime endsOn;
  final int maxBusinesses;
  final int maxPerBusinessMonth;
  final int maxPerMonth;
  final int maxTotal;
  final int subsidyBudgetCrc;
  final int launchBudgetCrc;
  final int subsidizedThisMonth;
  final int subsidizedTotal;
  final int subsidySpentCrc;
  final int subsidyRemainingCrc;
  final List<({String id, String name})> businesses;
}

// ---------- Seguridad (administración) ----------

class SecurityEvent {
  const SecurityEvent({
    required this.id,
    required this.occurredAt,
    required this.kind,
    required this.label,
    required this.severity,
    this.ip,
    this.method,
    this.path,
    this.userId,
    this.detail,
  });

  factory SecurityEvent.fromJson(Json j) => SecurityEvent(
    id: _int(j['id']),
    occurredAt: _instant(j['occurredAt']),
    kind: j['kind'] as String,
    label: j['label'] as String,
    severity: j['severity'] as String,
    ip: j['ip'] as String?,
    method: j['method'] as String?,
    path: j['path'] as String?,
    userId: j['userId'] as String?,
    detail: j['detail'] as String?,
  );

  final int id;
  final DateTime occurredAt;
  final String kind;
  final String label;

  /// LOW, MEDIUM, HIGH o CRITICAL.
  final String severity;
  final String? ip;
  final String? method;
  final String? path;
  final String? userId;
  final String? detail;
}

class IpBlock {
  const IpBlock({
    required this.ip,
    required this.blockedUntil,
    required this.reason,
    required this.timesBlocked,
  });

  factory IpBlock.fromJson(Json j) => IpBlock(
    ip: j['ip'] as String,
    blockedUntil: _instant(j['blockedUntil']),
    reason: j['reason'] as String,
    timesBlocked: _int(j['timesBlocked']),
  );

  final String ip;
  final DateTime blockedUntil;
  final String reason;
  final int timesBlocked;
}

class SecurityOverview {
  const SecurityOverview({
    required this.enabled,
    required this.blocked,
    required this.last24h,
    required this.events,
  });

  factory SecurityOverview.fromJson(Json j) => SecurityOverview(
    enabled: j['enabled'] as bool? ?? true,
    blocked: _list(j['blocked'], IpBlock.fromJson),
    last24h: {
      for (final e in ((j['last24h'] as Map?) ?? const {}).entries) '${e.key}': _int(e.value),
    },
    events: _list(j['events'], SecurityEvent.fromJson),
  );

  final bool enabled;
  final List<IpBlock> blocked;

  /// Eventos de las últimas 24 h por tipo.
  final Map<String, int> last24h;
  final List<SecurityEvent> events;

  int get eventsLast24h => last24h.values.fold(0, (a, b) => a + b);
}
