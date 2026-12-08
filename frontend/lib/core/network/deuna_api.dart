import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../format/formatters.dart';
import '../models/models.dart';
import 'api_client.dart';

/// Todos los endpoints de la API de DEUNA. Los errores salen como [ApiError].
class DeunaApi {
  DeunaApi(this._dio);

  final Dio _dio;

  Future<T> _call<T>(Future<T> Function() request) async {
    try {
      return await request();
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  Future<Json> _get(String path, [Map<String, dynamic>? query]) =>
      _call(() async => (await _dio.get<Json>(path, queryParameters: query)).data!);

  Future<List<dynamic>> _getList(String path, [Map<String, dynamic>? query]) =>
      _call(() async => (await _dio.get<List<dynamic>>(path, queryParameters: query)).data!);

  Future<Json> _post(String path, [Object? body]) =>
      _call(() async => (await _dio.post<Json>(path, data: body)).data!);

  Future<Json> _put(String path, Object body) =>
      _call(() async => (await _dio.put<Json>(path, data: body)).data!);

  // ---------- Sesión ----------

  Future<({String token, AppUser user})> login(String email, String password) async {
    final j = await _post('/api/v1/auth/login', {'email': email, 'password': password});
    return (token: j['accessToken'] as String, user: AppUser.fromJson(j['user'] as Json));
  }

  Future<({String token, AppUser user})> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  }) async {
    final j = await _post('/api/v1/auth/register', {
      'email': email,
      'password': password,
      'fullName': fullName,
      'acceptTerms': true,
      if (phone != null && phone.isNotEmpty) 'phone': phone,
    });
    return (token: j['accessToken'] as String, user: AppUser.fromJson(j['user'] as Json));
  }

  Future<AppUser> me() async => AppUser.fromJson(await _get('/api/v1/me'));

  /// Cambia la contraseña con la actual. Las demás sesiones se cierran; devuelve una nueva.
  Future<({String token, AppUser user})> changePassword(String current, String next) async {
    final j = await _post('/api/v1/auth/change-password', {
      'currentPassword': current,
      'newPassword': next,
    });
    return (token: j['accessToken'] as String, user: AppUser.fromJson(j['user'] as Json));
  }

  /// Cierra la sesión en todos los dispositivos (incluido este).
  Future<void> logoutAll() => _call(() => _dio.post<void>('/api/v1/auth/logout-all'));

  // ---------- Seguridad (administración) ----------

  Future<SecurityOverview> adminSecurity() async =>
      SecurityOverview.fromJson(await _get('/api/v1/admin/security'));

  Future<void> adminBlockIp(String ip, String? reason) => _call(
    () => _dio.post<void>(
      '/api/v1/admin/security/block',
      data: {'ip': ip, if (reason != null && reason.isNotEmpty) 'reason': reason},
    ),
  );

  Future<void> adminUnblockIp(String ip) =>
      _call(() => _dio.post<void>('/api/v1/admin/security/unblock', data: {'ip': ip}));

  /// El dueño acepta la versión vigente de los Términos para establecimientos.
  Future<AppUser> acceptBusinessTerms() async =>
      AppUser.fromJson(await _post('/api/v1/me/business-terms'));

  Future<AppUser> updateMe(String fullName, String? phone) async =>
      AppUser.fromJson(await _put('/api/v1/me', {'fullName': fullName, 'phone': phone}));

  // ---------- Catálogo ----------

  Future<AppInfo> appInfo() async => AppInfo.fromJson(await _get('/api/v1/app-info'));

  Future<List<Category>> categories() async =>
      (await _getList('/api/v1/categories')).map((e) => Category.fromJson(e as Json)).toList();

  Future<List<BusinessSummary>> searchBusinesses({
    double? lat,
    double? lng,
    int? radiusKm,
    String? query,
    String? category,
    String? sort,
    int? maxPrice,
    double? minRating,
  }) async {
    final list = await _getList('/api/v1/businesses', {
      'lat': ?lat,
      'lng': ?lng,
      'radiusKm': ?radiusKm,
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      'category': ?category,
      'sort': ?sort,
      'maxPrice': ?maxPrice,
      'minRating': ?minRating,
    });
    return list.map((e) => BusinessSummary.fromJson(e as Json)).toList();
  }

  Future<BusinessDetail> business(String id) async =>
      BusinessDetail.fromJson(await _get('/api/v1/businesses/$id'));

  Future<ReviewPage> reviews(String businessId, {int page = 0, int size = 50}) async =>
      ReviewPage.fromJson(
        await _get('/api/v1/businesses/$businessId/reviews', {'page': page, 'size': size}),
      );

  Future<Availability> availability({
    required String businessId,
    required String serviceId,
    required DateTime date,
    String? staffId,
  }) async => Availability.fromJson(
    await _get('/api/v1/businesses/$businessId/availability', {
      'serviceId': serviceId,
      'date': isoDate(date),
      'staffId': ?staffId,
    }),
  );

  // ---------- Reservas ----------

  Future<Booking> hold({
    required String businessId,
    required String serviceId,
    String? staffId,
    required DateTime startsAt,
  }) async => Booking.fromJson(
    await _post('/api/v1/bookings/holds', {
      'businessId': businessId,
      'serviceId': serviceId,
      'staffId': ?staffId,
      'startsAt': startsAt.toUtc().toIso8601String(),
    }),
  );

  Future<Booking> booking(String id) async => Booking.fromJson(await _get('/api/v1/bookings/$id'));

  Future<Booking> confirm(String id, String? notes) async =>
      Booking.fromJson(await _post('/api/v1/bookings/$id/confirm', {'notes': notes}));

  Future<void> releaseHold(String id) =>
      _call(() => _dio.delete<void>('/api/v1/bookings/$id/hold'));

  Future<Booking> cancel(String id) async =>
      Booking.fromJson(await _post('/api/v1/bookings/$id/cancel'));

  Future<List<Booking>> myBookings() async =>
      (await _getList('/api/v1/me/bookings')).map((e) => Booking.fromJson(e as Json)).toList();

  Future<Booking> review(String bookingId, int rating, String? comment) async => Booking.fromJson(
    await _post('/api/v1/bookings/$bookingId/review', {'rating': rating, 'comment': comment}),
  );

  // ---------- Favoritos ----------

  Future<List<String>> favoriteIds() async =>
      (await _getList('/api/v1/me/favorites/ids')).cast<String>();

  Future<List<BusinessSummary>> favorites({double? lat, double? lng}) async => (await _getList(
    '/api/v1/me/favorites',
    {'lat': ?lat, 'lng': ?lng},
  )).map((e) => BusinessSummary.fromJson(e as Json)).toList();

  Future<void> setFavorite(String businessId, bool favorite) => _call(
    () => favorite
        ? _dio.put<void>('/api/v1/me/favorites/$businessId')
        : _dio.delete<void>('/api/v1/me/favorites/$businessId'),
  );

  // ---------- Panel del negocio ----------

  Future<OwnerBusiness> ownerBusiness() async =>
      OwnerBusiness.fromJson(await _get('/api/v1/owner/business'));

  Future<OwnerBusiness> updateOwnerBusiness(Json body) async =>
      OwnerBusiness.fromJson(await _put('/api/v1/owner/business', body));

  Future<void> replaceHours(List<OpeningHours> days) => _call(
    () => _dio.put<void>(
      '/api/v1/owner/hours',
      data: {
        'days': [for (final d in days) d.toJson()],
      },
    ),
  );

  Future<OwnerStats> ownerStats() async => OwnerStats.fromJson(await _get('/api/v1/owner/stats'));

  Future<List<OwnerBooking>> ownerBookings(DateTime date) async => (await _getList(
    '/api/v1/owner/bookings',
    {'date': isoDate(date)},
  )).map((e) => OwnerBooking.fromJson(e as Json)).toList();

  Future<List<OwnerBooking>> ownerPending() async => (await _getList(
    '/api/v1/owner/bookings/pending',
  )).map((e) => OwnerBooking.fromJson(e as Json)).toList();

  /// action: accept | reject | complete | cancel
  Future<OwnerBooking> ownerAct(String bookingId, String action) async =>
      OwnerBooking.fromJson(await _post('/api/v1/owner/bookings/$bookingId/$action'));

  Future<void> saveService(String? id, Json body) => _call(
    () => id == null
        ? _dio.post<void>('/api/v1/owner/services', data: body)
        : _dio.put<void>('/api/v1/owner/services/$id', data: body),
  );

  Future<void> deleteService(String id) =>
      _call(() => _dio.delete<void>('/api/v1/owner/services/$id'));

  Future<void> saveStaff(String? id, Json body) => _call(
    () => id == null
        ? _dio.post<void>('/api/v1/owner/staff', data: body)
        : _dio.put<void>('/api/v1/owner/staff/$id', data: body),
  );

  Future<void> deleteStaff(String id) => _call(() => _dio.delete<void>('/api/v1/owner/staff/$id'));

  // ---------- Cuenta ----------

  Future<AppUser> verifyEmail(String token) async =>
      AppUser.fromJson(await _post('/api/v1/auth/verify-email', {'token': token}));

  Future<void> resendVerification() =>
      _call(() => _dio.post<void>('/api/v1/auth/resend-verification'));

  Future<void> forgotPassword(String email) =>
      _call(() => _dio.post<void>('/api/v1/auth/forgot-password', data: {'email': email}));

  Future<({String token, AppUser user})> resetPassword(String token, String password) async {
    final j = await _post('/api/v1/auth/reset-password', {'token': token, 'password': password});
    return (token: j['accessToken'] as String, user: AppUser.fromJson(j['user'] as Json));
  }

  Future<void> deleteAccount(String password) =>
      _call(() => _dio.delete<void>('/api/v1/me', data: {'password': password}));

  // ---------- Agendar distinto ----------

  Future<List<QuickSlot>> quickSlots({
    required double lat,
    required double lng,
    required ServiceKind kind,
    int radiusKm = 10,
  }) async => (await _getList('/api/v1/businesses/quick-slots', {
    'lat': lat,
    'lng': lng,
    'kind': kind.api,
    'radiusKm': radiusKm,
  })).map((e) => QuickSlot.fromJson(e as Json)).toList();

  /// Null si no hay historial suficiente (la API responde 204).
  Future<RebookSuggestion?> rebook() => _call(() async {
    final response = await _dio.get<Json>('/api/v1/me/rebook');
    final data = response.data;
    return response.statusCode == 204 || data == null ? null : RebookSuggestion.fromJson(data);
  });

  Future<void> joinWaitlist({
    required String businessId,
    required String serviceId,
    String? staffId,
    required DateTime day,
    int? fromMinute,
    int? toMinute,
  }) => _call(
    () => _dio.post<void>(
      '/api/v1/waitlist',
      data: {
        'businessId': businessId,
        'serviceId': serviceId,
        'staffId': ?staffId,
        'day': isoDate(day),
        'fromMinute': ?fromMinute,
        'toMinute': ?toMinute,
      },
    ),
  );

  Future<List<WaitlistEntry>> myWaitlist() async => (await _getList(
    '/api/v1/me/waitlist',
  )).map((e) => WaitlistEntry.fromJson(e as Json)).toList();

  Future<void> leaveWaitlist(String id) => _call(() => _dio.delete<void>('/api/v1/waitlist/$id'));

  Future<Booking> confirmAttendance(String bookingId) async =>
      Booking.fromJson(await _post('/api/v1/bookings/$bookingId/attendance'));

  // ---------- Avisos ----------

  Future<List<AppNotification>> notifications() async => (await _getList(
    '/api/v1/me/notifications',
  )).map((e) => AppNotification.fromJson(e as Json)).toList();

  Future<int> unreadNotifications() async =>
      ((await _get('/api/v1/me/notifications/unread-count'))['unread'] as num).toInt();

  Future<void> markNotificationsRead() =>
      _call(() => _dio.post<void>('/api/v1/me/notifications/read-all'));

  // ---------- Fotos del negocio ----------

  Future<Photo> uploadPhoto(List<int> bytes, String filename, String caption) async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: filename),
      'caption': caption,
    });
    return Photo.fromJson(
      await _call(() async => (await _dio.post<Json>('/api/v1/owner/photos', data: form)).data!),
    );
  }

  Future<void> deletePhoto(String id) => _call(() => _dio.delete<void>('/api/v1/owner/photos/$id'));

  // ---------- Administración ----------

  Future<AdminOverview> adminOverview() async =>
      AdminOverview.fromJson(await _get('/api/v1/admin/overview'));

  Future<List<AdminBusiness>> adminBusinesses({String? status}) async => (await _getList(
    '/api/v1/admin/businesses',
    {'status': ?status},
  )).map((e) => AdminBusiness.fromJson(e as Json)).toList();

  Future<void> adminCreateBusiness(Json body) =>
      _call(() => _dio.post<void>('/api/v1/admin/businesses', data: body));

  Future<void> adminSetBusinessStatus(String id, {required bool approve}) => _call(
    () => _dio.post<void>('/api/v1/admin/businesses/$id/${approve ? 'approve' : 'suspend'}'),
  );

  Future<List<AdminUser>> adminUsers({String? query}) async => (await _getList(
    '/api/v1/admin/users',
    {'q': ?query},
  )).map((e) => AdminUser.fromJson(e as Json)).toList();

  Future<List<AdminBooking>> adminBookings({String? status}) async => (await _getList(
    '/api/v1/admin/bookings',
    {'status': ?status},
  )).map((e) => AdminBooking.fromJson(e as Json)).toList();

  Future<void> adminSetCategory(String slug, bool active) =>
      _call(() => _dio.put<void>('/api/v1/admin/categories/$slug', data: {'active': active}));

  Future<int> adminCommission() async =>
      ((await _get('/api/v1/admin/settings'))['commissionBasisPoints'] as num).toInt();

  Future<void> adminSetCommission(int basisPoints) => _call(
    () => _dio.put<void>('/api/v1/admin/settings', data: {'commissionBasisPoints': basisPoints}),
  );

  Future<List<Promotion>> adminPromotions() async => (await _getList(
    '/api/v1/admin/promotions',
  )).map((e) => Promotion.fromJson(e as Json)).toList();

  Future<void> adminUpdatePromotion(String id, Json body) =>
      _call(() => _dio.put<void>('/api/v1/admin/promotions/$id', data: body));

  Future<void> adminEnroll(String promotionId, String businessId, {required bool enroll}) => _call(
    () => enroll
        ? _dio.post<void>('/api/v1/admin/promotions/$promotionId/businesses/$businessId')
        : _dio.delete<void>('/api/v1/admin/promotions/$promotionId/businesses/$businessId'),
  );
}

final deunaApiProvider = Provider<DeunaApi>((ref) => DeunaApi(ref.watch(dioProvider)));
