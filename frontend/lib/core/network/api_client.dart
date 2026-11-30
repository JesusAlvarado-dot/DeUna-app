import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';

/// Error de la API ya traducido: `code` estable (p. ej. `SLOT_TAKEN`) y mensaje en español.
class ApiError implements Exception {
  const ApiError({required this.code, required this.message, this.status, this.fields = const {}});

  final String code;
  final String message;
  final int? status;
  final Map<String, String> fields;

  static ApiError from(Object error) {
    if (error is ApiError) return error;
    if (error is DioException) {
      final response = error.response;
      final data = response?.data;
      if (data is Map && data['code'] is String) {
        final fields = <String, String>{};
        if (data['fields'] is Map) {
          (data['fields'] as Map).forEach((k, v) => fields['$k'] = '$v');
        }
        return ApiError(
          code: data['code'] as String,
          message: (data['detail'] as String?) ?? 'Ocurrió un error.',
          status: response?.statusCode,
          fields: fields,
        );
      }
      if (response?.statusCode == 401) {
        return const ApiError(
          code: 'UNAUTHORIZED',
          message: 'Tu sesión venció. Iniciá sesión de nuevo.',
          status: 401,
        );
      }
      if (response?.statusCode == 403) {
        return const ApiError(
          code: 'FORBIDDEN',
          message: 'No tenés permiso para esto.',
          status: 403,
        );
      }
      return const ApiError(
        code: 'NETWORK',
        message: 'No pudimos conectar con DEUNA. Revisá tu conexión e intentá de nuevo.',
      );
    }
    return const ApiError(code: 'UNKNOWN', message: 'Ocurrió un error inesperado.');
  }

  @override
  String toString() => message;
}

/// Guarda el token de la sesión para el interceptor y avisa cuando la API responde 401.
class AuthTokenHolder {
  String? token;
  void Function()? onUnauthorized;
}

final authTokenHolderProvider = Provider<AuthTokenHolder>((ref) => AuthTokenHolder());

final dioProvider = Provider<Dio>((ref) {
  final holder = ref.watch(authTokenHolderProvider);
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      headers: const {'Accept': 'application/json'},
    ),
  );
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final token = holder.token;
        if (token != null) options.headers['Authorization'] = 'Bearer $token';
        handler.next(options);
      },
      onError: (error, handler) {
        final sentToken = error.requestOptions.headers.containsKey('Authorization');
        if (error.response?.statusCode == 401 && sentToken) {
          holder.onUnauthorized?.call();
        }
        handler.next(error);
      },
    ),
  );
  return dio;
});
