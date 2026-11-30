/// Modelos que espejan las respuestas de la API de DEUNA.
///
/// Dinero: siempre `int` en colones (nunca `double`). Fechas: instantes UTC de la API; se
/// muestran en hora de Costa Rica con `core/format/formatters.dart`.
library;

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
  });

  factory AppUser.fromJson(Json j) => AppUser(
    id: j['id'] as String,
    email: j['email'] as String,
    fullName: j['fullName'] as String,
    phone: j['phone'] as String?,
    role: _role(j['role'] as String),
    businessId: j['businessId'] as String?,
  );

  final String id;
  final String email;
  final String fullName;
  final String? phone;
  final Role role;
  final String? businessId;

  bool get isOwner => role == Role.businessOwner;
  String get firstName => fullName.split(' ').first;
}

class AppInfo {
  const AppInfo({required this.demoMode, required this.holdMinutes, required this.maxDaysAhead});

  factory AppInfo.fromJson(Json j) => AppInfo(
    demoMode: j['demoMode'] as bool,
    holdMinutes: _int(j['holdMinutes']),
    maxDaysAhead: _int(j['maxDaysAhead']),
  );

  final bool demoMode;
  final int holdMinutes;
  final int maxDaysAhead;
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
  const BusinessSummary({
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
  });

  factory ServiceItem.fromJson(Json j) => ServiceItem(
    id: j['id'] as String,
    name: j['name'] as String,
    description: j['description'] as String?,
    durationMinutes: _int(j['durationMinutes']),
    priceCrc: _int(j['priceCrc']),
    active: (j['active'] as bool?) ?? true,
  );

  final String id;
  final String name;
  final String? description;
  final int durationMinutes;
  final int priceCrc;
  final bool active;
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
  const BusinessDetail({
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

enum BookingStatus { held, pending, confirmed, completed, cancelled, rejected, expired }

BookingStatus _status(String v) => BookingStatus.values.firstWhere(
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
  };

  bool get isUpcoming =>
      this == BookingStatus.held ||
      this == BookingStatus.pending ||
      this == BookingStatus.confirmed;
}

class Booking {
  const Booking({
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
  });

  factory Booking.fromJson(Json j) => Booking(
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

  /// Hora del servidor al responder: el contador de la retención se calcula contra ella,
  /// no contra el reloj del teléfono (que puede estar desfasado).
  final DateTime serverTime;
}

// ---------- Panel del negocio ----------

class OwnerBusiness {
  const OwnerBusiness({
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
  );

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
  );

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
