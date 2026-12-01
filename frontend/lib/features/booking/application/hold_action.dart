import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/deuna_api.dart';
import '../../../core/widgets/common.dart';
import '../../auth/application/session_controller.dart';
import '../../auth/presentation/account_screens.dart';

/// Aparta un espacio y abre la confirmación (con la cuenta regresiva de 10 minutos).
///
/// Sin sesión lleva al acceso; con el correo sin confirmar explica por qué no puede reservar.
/// Devuelve true si el espacio quedó apartado.
Future<bool> holdAndCheckout(
  BuildContext context,
  WidgetRef ref, {
  required String businessId,
  required String serviceId,
  String? staffId,
  required DateTime startsAt,
}) async {
  if (ref.read(currentUserProvider) == null) {
    showSnack(context, 'Iniciá sesión para apartar el espacio.');
    final here = GoRouterState.of(context).uri.toString();
    await context.push(Uri(path: AppRoutes.login, queryParameters: {'from': here}).toString());
    return false;
  }
  try {
    final booking = await ref
        .read(deunaApiProvider)
        .hold(businessId: businessId, serviceId: serviceId, staffId: staffId, startsAt: startsAt);
    if (context.mounted) await context.push(AppRoutes.booking(booking.id));
    return true;
  } catch (e) {
    if (!context.mounted) return false;
    final error = ApiError.from(e);
    if (error.code == 'EMAIL_NOT_VERIFIED') {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.mark_email_unread_outlined),
          title: const Text('Confirmá tu correo'),
          content: const Text(
            'Para cuidar los espacios de las barberías, solo las cuentas con correo confirmado '
            'pueden reservar. Abrí el enlace que te enviamos.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
            const ResendVerificationButton(),
          ],
        ),
      );
    } else {
      showSnack(context, error.message);
    }
    return false;
  }
}
