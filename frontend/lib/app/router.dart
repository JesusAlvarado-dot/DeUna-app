import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/admin/admin_screens.dart';
import '../features/admin/admin_security_screen.dart';
import '../features/auth/application/session_controller.dart';
import '../features/auth/presentation/account_screens.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/booking/presentation/booking_flow_screen.dart';
import '../features/booking/presentation/checkout_screen.dart';
import '../features/booking/presentation/my_bookings_screen.dart';
import '../features/business/presentation/business_screen.dart';
import '../features/business/presentation/reviews_screen.dart';
import '../features/explore/presentation/explore_screen.dart';
import '../features/explore/presentation/map_screen.dart';
import '../features/explore/presentation/quick_slots_screen.dart';
import '../features/legal/legal_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/favorites/presentation/favorites_screen.dart';
import '../features/owner/presentation/owner_agenda_screen.dart';
import '../features/owner/presentation/owner_business_screen.dart';
import '../features/owner/presentation/owner_dashboard_screen.dart';
import '../features/owner/presentation/owner_services_screen.dart';
import '../features/owner/presentation/owner_staff_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/welcome/presentation/welcome_screen.dart';
import 'shells.dart';

/// Rutas en español (son visibles en la web).
abstract final class AppRoutes {
  static const welcome = '/';
  static const loading = '/cargando';
  static const login = '/acceso';
  static const register = '/registro';
  static const explore = '/explorar';
  static const map = '/mapa';
  static const bookings = '/reservas';
  static const favorites = '/favoritos';
  static const profile = '/perfil';
  static const panel = '/panel';
  static const panelAgenda = '/panel/agenda';
  static const panelServices = '/panel/servicios';
  static const panelStaff = '/panel/equipo';
  static const panelBusiness = '/panel/negocio';
  static const admin = '/admin';
  static const adminBusinesses = '/admin/barberias';
  static const adminPromotion = '/admin/promocion';
  static const adminActivity = '/admin/actividad';
  static const adminSettings = '/admin/configuracion';
  static const adminSecurity = '/admin/seguridad';
  static const forgotPassword = '/recuperar';
  static const resetPassword = '/restablecer';
  static const verifyEmail = '/verificar';
  static const legal = '/legal';
  static final terms = LegalDocument.terms.path;
  static final privacy = LegalDocument.privacy.path;
  static final community = LegalDocument.community.path;
  static final businessTerms = LegalDocument.business.path;
  static final accountDeletion = LegalDocument.accountDeletion.path;
  static const notifications = '/avisos';
  static const quick = '/de-una';

  static String business(String id) => '/barberia/$id';
  static String reviews(String id) => '/barberia/$id/resenas';
  static String book(String id, {String? serviceId, String? staffId}) => Uri(
    path: '/barberia/$id/reservar',
    queryParameters: {'servicio': ?serviceId, 'barbero': ?staffId},
  ).toString();
  static String booking(String id) => '/reserva/$id';
}

bool _needsCustomer(String path) =>
    path.startsWith(AppRoutes.bookings) ||
    path.startsWith(AppRoutes.favorites) ||
    path.startsWith(AppRoutes.notifications) ||
    path.startsWith('/reserva/') ||
    path.endsWith('/reservar');

bool _needsOwner(String path) => path.startsWith(AppRoutes.panel);

bool _needsAdmin(String path) => path == AppRoutes.admin || path.startsWith('${AppRoutes.admin}/');

bool _needsSession(String path) => _needsCustomer(path) || _needsOwner(path) || _needsAdmin(path);

String _homeFor(SignedIn session) => session.user.isAdmin
    ? AppRoutes.admin
    : (session.user.isOwner ? AppRoutes.panel : AppRoutes.explore);

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: AppRoutes.welcome,
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      final path = state.matchedLocation;
      final here = state.uri.toString();
      final from = state.uri.queryParameters['from'];

      if (session is SessionLoading) {
        if (path == AppRoutes.loading) return null;
        if (path == AppRoutes.welcome || _needsSession(path)) {
          return Uri(path: AppRoutes.loading, queryParameters: {'from': here}).toString();
        }
        return null;
      }

      if (path == AppRoutes.loading) {
        final target = from ?? AppRoutes.welcome;
        return target == AppRoutes.loading ? AppRoutes.welcome : target;
      }

      if (session is SignedOut) {
        if (_needsSession(path)) {
          return Uri(path: AppRoutes.login, queryParameters: {'from': here}).toString();
        }
        return null;
      }

      final signedIn = session as SignedIn;
      if (path == AppRoutes.login || path == AppRoutes.register) {
        return from ?? _homeFor(signedIn);
      }
      if (path == AppRoutes.welcome) return _homeFor(signedIn);
      if (_needsOwner(path) && !signedIn.user.isOwner) return _homeFor(signedIn);
      if (_needsAdmin(path) && !signedIn.user.isAdmin) return _homeFor(signedIn);
      return null;
    },
    routes: [
      GoRoute(path: AppRoutes.welcome, builder: (_, _) => const WelcomeScreen()),
      GoRoute(
        path: AppRoutes.loading,
        builder: (_, _) => const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (_, state) => LoginScreen(from: state.uri.queryParameters['from']),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (_, state) => RegisterScreen(from: state.uri.queryParameters['from']),
      ),
      GoRoute(path: AppRoutes.forgotPassword, builder: (_, _) => const ForgotPasswordScreen()),
      GoRoute(
        path: AppRoutes.resetPassword,
        builder: (_, state) => ResetPasswordScreen(token: state.uri.queryParameters['token']),
      ),
      GoRoute(
        path: AppRoutes.verifyEmail,
        builder: (_, state) => VerifyEmailScreen(token: state.uri.queryParameters['token']),
      ),
      // Públicas: se pueden abrir sin sesión (Google Play pide un enlace a la privacidad y a
      // cómo eliminar la cuenta).
      GoRoute(path: AppRoutes.legal, builder: (_, _) => const LegalHubScreen()),
      for (final doc in LegalDocument.values)
        GoRoute(
          path: doc.path,
          builder: (_, _) => LegalScreen(document: doc),
        ),
      GoRoute(path: AppRoutes.notifications, builder: (_, _) => const NotificationsScreen()),
      GoRoute(path: AppRoutes.quick, builder: (_, _) => const QuickSlotsScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => CustomerShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: AppRoutes.explore, builder: (_, _) => const ExploreScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: AppRoutes.map, builder: (_, _) => const MapScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: AppRoutes.bookings, builder: (_, _) => const MyBookingsScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: AppRoutes.favorites, builder: (_, _) => const FavoritesScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: AppRoutes.profile, builder: (_, _) => const ProfileScreen())],
          ),
        ],
      ),
      GoRoute(
        path: '/barberia/:id',
        builder: (_, state) => BusinessScreen(businessId: state.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'resenas',
            builder: (_, state) => ReviewsScreen(businessId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: 'reservar',
            builder: (_, state) => BookingFlowScreen(
              businessId: state.pathParameters['id']!,
              initialServiceId: state.uri.queryParameters['servicio'],
              initialStaffId: state.uri.queryParameters['barbero'],
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/reserva/:id',
        builder: (_, state) => CheckoutScreen(bookingId: state.pathParameters['id']!),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => OwnerShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: AppRoutes.panel, builder: (_, _) => const OwnerDashboardScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: AppRoutes.panelAgenda, builder: (_, _) => const OwnerAgendaScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.panelServices,
                builder: (_, _) => const OwnerServicesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: AppRoutes.panelStaff, builder: (_, _) => const OwnerStaffScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.panelBusiness,
                builder: (_, _) => const OwnerBusinessScreen(),
              ),
            ],
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AdminShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.admin,
                builder: (_, _) => const AdminOverviewScreen(),
                routes: [
                  // Enlace de los correos de alerta de seguridad.
                  GoRoute(path: 'seguridad', builder: (_, _) => const AdminSecurityScreen()),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.adminBusinesses,
                builder: (_, _) => const AdminBusinessesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.adminPromotion,
                builder: (_, _) => const AdminPromotionScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.adminActivity,
                builder: (_, _) => const AdminActivityScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.adminSettings,
                builder: (_, _) => const AdminSettingsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
