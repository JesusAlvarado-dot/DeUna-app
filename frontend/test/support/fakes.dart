import 'package:deuna/core/location/location_service.dart';
import 'package:deuna/core/models/models.dart';
import 'package:deuna/core/network/api_client.dart';
import 'package:deuna/core/network/deuna_api.dart';
import 'package:deuna/features/auth/application/session_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Datos de prueba con la misma forma que devuelve la API.
Json businessJson() => {
  'id': 'b1',
  'name': 'Barbería de Prueba',
  'categorySlug': 'barberia',
  'description': 'Una barbería para pruebas.',
  'phone': '2222-0000',
  'address': 'Calle 1',
  'district': 'Escalante',
  'canton': 'San José',
  'province': 'San José',
  'latitude': 9.93,
  'longitude': -84.06,
  'ratingAverage': 4.5,
  'ratingCount': 2,
  'accentHue': 12,
  'openNow': true,
  'photos': [
    {'id': 'p1', 'url': null, 'caption': 'Fachada'},
  ],
  'hours': [
    for (var d = 1; d <= 7; d++) {'dayOfWeek': d, 'openMinute': 540, 'closeMinute': 1140},
  ],
  'services': [
    {
      'id': 's1',
      'name': 'Corte clásico',
      'description': null,
      'durationMinutes': 30,
      'priceCrc': 4000,
    },
    {
      'id': 's2',
      'name': 'Corte + barba',
      'description': null,
      'durationMinutes': 60,
      'priceCrc': 6500,
    },
  ],
  'staff': [
    {
      'id': 'k1',
      'displayName': 'Kevin Mora',
      'specialty': 'Fades',
      'bio': null,
      'ratingAverage': 4.8,
      'ratingCount': 5,
    },
    {
      'id': 'k2',
      'displayName': 'Daniela Vega',
      'specialty': 'Clásicos',
      'bio': null,
      'ratingAverage': null,
      'ratingCount': 0,
    },
  ],
  'recentReviews': <Json>[],
};

Json bookingJson({required String status, required DateTime serverTime, DateTime? holdExpiresAt}) =>
    {
      'id': 'r1',
      'status': status,
      'businessId': 'b1',
      'businessName': 'Barbería de Prueba',
      'businessAddress': 'Calle 1',
      'accentHue': 12,
      'staffId': 'k1',
      'staffName': 'Kevin Mora',
      'serviceId': 's1',
      'serviceName': 'Corte clásico',
      'priceCrc': 4000,
      'durationMinutes': 30,
      'startsAt': serverTime.add(const Duration(hours: 3)).toIso8601String(),
      'endsAt': serverTime.add(const Duration(hours: 3, minutes: 30)).toIso8601String(),
      'holdExpiresAt': holdExpiresAt?.toIso8601String(),
      'notes': null,
      'canCancel': status == 'PENDING',
      'canReview': false,
      'reviewed': false,
      'serverTime': serverTime.toIso8601String(),
    };

/// API falsa: responde en memoria y registra lo que se le pide.
class FakeDeunaApi extends DeunaApi {
  FakeDeunaApi() : super(Dio());

  final calls = <String>[];

  /// Categoría del negocio y de las reservas falsas (`barberia`, `unas`).
  String categorySlug = 'barberia';
  DateTime now = DateTime.utc(2030, 1, 7, 14);
  String bookingStatus = 'HELD';

  /// Tiempo que le queda a la retención según el servidor (negativo = ya venció).
  Duration holdLeft = const Duration(minutes: 10);

  @override
  Future<AppInfo> appInfo() async =>
      const AppInfo(demoMode: true, holdMinutes: 10, maxDaysAhead: 30);

  @override
  Future<List<Category>> categories() async => const [];

  @override
  Future<SecurityOverview> adminSecurity() async => SecurityOverview.fromJson({
    'enabled': true,
    'blocked': [
      {
        'ip': '203.0.113.7',
        'blockedUntil': now.add(const Duration(hours: 1)).toIso8601String(),
        'reason': 'Ruta trampa',
        'timesBlocked': 1,
      },
    ],
    'last24h': {'HONEYPOT': 1, 'LOGIN_FAILED': 4},
    'events': [
      {
        'id': 2,
        'occurredAt': now.toIso8601String(),
        'kind': 'HONEYPOT',
        'label': 'Ruta trampa',
        'severity': 'CRITICAL',
        'ip': '203.0.113.7',
        'method': 'GET',
        'path': '/.env',
        'detail': 'Agente: curl/8.0',
      },
      {
        'id': 1,
        'occurredAt': now.toIso8601String(),
        'kind': 'LOGIN_FAILED',
        'label': 'Acceso fallido',
        'severity': 'LOW',
        'ip': '198.51.100.4',
        'method': 'POST',
        'path': '/api/v1/auth/login',
      },
    ],
  });

  @override
  Future<void> adminUnblockIp(String ip) async => calls.add('unblock:$ip');

  @override
  Future<({String token, AppUser user})> changePassword(String current, String next) async {
    calls.add('changePassword');
    if (current != 'clave-actual-1') {
      throw const ApiError(
        code: 'BAD_CREDENTIALS',
        message: 'La contraseña actual no es correcta.',
        status: 401,
      );
    }
    return (
      token: 'token-nuevo',
      user: const AppUser(
        id: 'u1',
        email: 'cliente@prueba.cr',
        fullName: 'Cliente Prueba',
        phone: null,
        role: Role.customer,
        businessId: null,
      ),
    );
  }

  @override
  Future<AppUser> acceptBusinessTerms() async {
    calls.add('acceptBusinessTerms');
    return const AppUser(
      id: 'o1',
      email: 'dueno@prueba.cr',
      fullName: 'Dueño Prueba',
      phone: null,
      role: Role.businessOwner,
      businessId: 'b1',
    );
  }

  @override
  Future<BusinessDetail> business(String id) async =>
      BusinessDetail.fromJson({...businessJson(), 'categorySlug': categorySlug});

  @override
  Future<Booking> booking(String id) async => Booking.fromJson({
    ...bookingJson(
      status: bookingStatus,
      serverTime: now,
      holdExpiresAt: bookingStatus == 'HELD' ? now.add(holdLeft) : null,
    ),
    'categorySlug': categorySlug,
  });

  @override
  Future<Booking> confirm(String id, String? notes) async {
    calls.add('confirm:$id:${notes ?? ''}');
    bookingStatus = 'PENDING';
    return booking(id);
  }

  @override
  Future<void> releaseHold(String id) async => calls.add('release:$id');

  @override
  Future<List<Booking>> myBookings() async => const [];

  @override
  Future<List<String>> favoriteIds() async => const [];

  @override
  Future<RebookSuggestion?> rebook() async => null;

  @override
  Future<int> unreadNotifications() async => 0;

  @override
  Future<List<WaitlistEntry>> myWaitlist() async => const [];

  @override
  Future<void> joinWaitlist({
    required String businessId,
    required String serviceId,
    String? staffId,
    required DateTime day,
    int? fromMinute,
    int? toMinute,
  }) async => calls.add('waitlist:$businessId:${fromMinute ?? 0}-${toMinute ?? 1440}');

  @override
  Future<List<QuickSlot>> quickSlots({
    required double lat,
    required double lng,
    required ServiceKind kind,
    int radiusKm = 10,
  }) async {
    calls.add('quick:${kind.api}');
    if (kind == ServiceKind.barba) return const [];
    return [
      QuickSlot(
        businessId: 'b1',
        businessName: 'Barbería de Prueba',
        accentHue: 12,
        distanceKm: 1.2,
        ratingAverage: 4.6,
        ratingCount: 8,
        serviceId: 's1',
        serviceName: 'Corte clásico',
        priceCrc: 4000,
        durationMinutes: 30,
        startsAt: now.add(const Duration(hours: 2)),
      ),
    ];
  }

  /// Día sin espacios para probar la lista de espera.
  bool fullDay = false;

  @override
  Future<Availability> availability({
    required String businessId,
    required String serviceId,
    required DateTime date,
    String? staffId,
  }) async {
    calls.add('availability:$serviceId:${staffId ?? 'any'}');
    if (fullDay) return const Availability(open: true, slots: []);
    final start = DateTime.utc(date.year, date.month, date.day, 15); // 9:00 en Costa Rica
    return Availability(
      open: true,
      slots: [
        for (var i = 0; i < 3; i++)
          Slot(
            startsAt: start.add(Duration(minutes: 30 * i)),
            endsAt: start.add(Duration(minutes: 30 * i + 30)),
            time: '',
            staffIds: staffId == null ? const ['k1', 'k2'] : [staffId],
          ),
      ],
    );
  }
}

/// Fuente de ubicación fija para pruebas (sin pedir permisos).
class FixedLocationService extends LocationService {
  @override
  Future<UserLocation> current() async => sanJoseCenter;
}

/// Overrides comunes: API falsa y token en memoria (sin sesión guardada).
List<Override> testOverrides(FakeDeunaApi api) => [
  deunaApiProvider.overrideWithValue(api),
  tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
  authTokenHolderProvider.overrideWithValue(AuthTokenHolder()),
  locationServiceProvider.overrideWithValue(FixedLocationService()),
];

/// API falsa que además acepta cualquier acceso como cliente.
class FakeLoginApi extends FakeDeunaApi {
  @override
  Future<({String token, AppUser user})> login(String email, String password) async {
    calls.add('login');
    return (
      token: 'token-de-prueba',
      user: AppUser(
        id: 'u1',
        email: email,
        fullName: 'Cliente Prueba',
        phone: null,
        role: Role.customer,
        businessId: null,
      ),
    );
  }
}
