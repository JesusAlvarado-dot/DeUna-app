import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/models/models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/deuna_api.dart';

/// Estado de la sesión: cargando (al abrir la app), sin sesión, o con usuario.
sealed class SessionState {
  const SessionState();
}

class SessionLoading extends SessionState {
  const SessionLoading();
}

class SignedOut extends SessionState {
  const SignedOut();
}

class SignedIn extends SessionState {
  const SignedIn(this.user);
  final AppUser user;
}

/// Dónde se guarda el token. En pruebas se reemplaza por una versión en memoria.
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  static const _key = 'deuna_session_token';
  final _storage = const FlutterSecureStorage();

  @override
  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String token) => _storage.write(key: _key, value: token);

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

class MemoryTokenStore implements TokenStore {
  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;
}

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

final sessionProvider = NotifierProvider<SessionController, SessionState>(SessionController.new);

class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() {
    final holder = ref.read(authTokenHolderProvider);
    holder.onUnauthorized = _expire;
    Future.microtask(_restore);
    return const SessionLoading();
  }

  DeunaApi get _api => ref.read(deunaApiProvider);
  TokenStore get _store => ref.read(tokenStoreProvider);
  AuthTokenHolder get _holder => ref.read(authTokenHolderProvider);

  Future<void> _restore() async {
    final token = await _store.read();
    if (token == null) {
      state = const SignedOut();
      return;
    }
    _holder.token = token;
    try {
      state = SignedIn(await _api.me());
    } catch (_) {
      // Token vencido o API caída: se empieza sin sesión.
      await _clear();
    }
  }

  Future<AppUser> login(String email, String password) async {
    final result = await _api.login(email, password);
    await _start(result.token);
    state = SignedIn(result.user);
    return result.user;
  }

  Future<AppUser> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  }) async {
    final result = await _api.register(
      email: email,
      password: password,
      fullName: fullName,
      phone: phone,
    );
    await _start(result.token);
    state = SignedIn(result.user);
    return result.user;
  }

  Future<void> updateProfile(String fullName, String? phone) async {
    state = SignedIn(await _api.updateMe(fullName, phone));
  }

  /// Cambia la contraseña con el token del correo y deja la sesión iniciada.
  Future<AppUser> resetPassword(String token, String password) async {
    final result = await _api.resetPassword(token, password);
    await _start(result.token);
    state = SignedIn(result.user);
    return result.user;
  }

  /// Confirma el correo con el token del enlace. Si hay sesión, actualiza el usuario.
  Future<void> verifyEmail(String token) async {
    final user = await _api.verifyEmail(token);
    final current = state;
    if (current is SignedIn && current.user.id == user.id) {
      state = SignedIn(user);
    }
  }

  Future<void> acceptBusinessTerms() async {
    state = SignedIn(await _api.acceptBusinessTerms());
  }

  Future<void> refreshUser() async {
    if (state is! SignedIn) return;
    try {
      state = SignedIn(await _api.me());
    } catch (_) {
      // Sin conexión: se mantiene el usuario que ya teníamos.
    }
  }

  /// Cambia la contraseña; esta sesión sigue (con un token nuevo) y las demás se cierran.
  Future<void> changePassword(String current, String next) async {
    final result = await _api.changePassword(current, next);
    await _start(result.token);
    state = SignedIn(result.user);
  }

  /// Cierra la sesión en todos los dispositivos, este incluido.
  Future<void> logoutEverywhere() async {
    await _api.logoutAll();
    await _clear();
  }

  Future<void> deleteAccount(String password) async {
    await _api.deleteAccount(password);
    await _clear();
  }

  Future<void> logout() async {
    await _clear();
  }

  Future<void> _start(String token) async {
    _holder.token = token;
    await _store.write(token);
  }

  Future<void> _clear() async {
    _holder.token = null;
    await _store.clear();
    state = const SignedOut();
  }

  void _expire() {
    if (state is SignedIn) {
      _clear();
    }
  }
}

/// Usuario actual o null.
final currentUserProvider = Provider<AppUser?>((ref) {
  final session = ref.watch(sessionProvider);
  return session is SignedIn ? session.user : null;
});
