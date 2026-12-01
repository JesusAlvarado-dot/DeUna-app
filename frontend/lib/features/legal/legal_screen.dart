import 'package:flutter/material.dart';

import '../../core/config/env.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/common.dart';

enum LegalDocument { terms, privacy }

/// Términos y condiciones, y política de privacidad.
///
/// IMPORTANTE: este texto es una base redactada para DEUNA y debe revisarlo una persona
/// abogada en Costa Rica antes del lanzamiento (Ley 7472 del consumidor y Ley 8968 de
/// protección de datos). Ver docs/lanzamiento.md.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.document});

  final LegalDocument document;

  @override
  Widget build(BuildContext context) {
    final sections = document == LegalDocument.terms ? _terms : _privacy;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(document == LegalDocument.terms ? 'Términos y condiciones' : 'Privacidad'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: DeunaSpace.xxl),
        children: [
          ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: DeunaSpace.md),
                Text('Última actualización: 30 de noviembre de 2026', style: text.bodySmall),
                for (final (title, body) in sections) ...[
                  const SizedBox(height: DeunaSpace.xl),
                  Text(title, style: text.titleLarge),
                  const SizedBox(height: DeunaSpace.sm),
                  Text(body, style: text.bodyMedium),
                ],
                const SizedBox(height: DeunaSpace.xl),
                Text('Contacto: ${Env.supportEmail}', style: text.titleSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const _terms = [
  (
    '1. Qué es DEUNA',
    'DEUNA es una plataforma costarricense que conecta a personas con barberías y otros '
        'servicios para consultar precios, ver reseñas y reservar citas. DEUNA no presta los '
        'servicios: cada establecimiento es responsable del servicio que ofrece, su precio y su '
        'calidad.',
  ),
  (
    '2. Cuenta',
    'Para reservar necesitás una cuenta con un correo que confirmes. Sos responsable de '
        'mantener tu contraseña en privado. Podés eliminar tu cuenta cuando quieras desde tu '
        'perfil.',
  ),
  (
    '3. Reservas',
    'Al elegir un horario, el espacio queda apartado durante 10 minutos para que confirmes. Al '
        'confirmar, la reserva queda sujeta a la aceptación del establecimiento. El pago se hace '
        'directamente en el establecimiento: DEUNA no cobra a los clientes.',
  ),
  (
    '4. Cancelaciones y ausencias',
    'Podés cancelar una cita antes de su hora de inicio desde "Mis reservas". Si no llegás a '
        'una cita confirmada, el establecimiento puede registrarlo como ausencia; las ausencias '
        'repetidas pueden ser visibles para los establecimientos al recibir nuevas solicitudes.',
  ),
  (
    '5. Reseñas',
    'Solo pueden reseñar las personas cuya cita fue marcada como completada. Las reseñas deben '
        'ser honestas y respetuosas; DEUNA puede retirar contenido ofensivo, falso o que exponga '
        'datos personales.',
  ),
  (
    '6. Establecimientos',
    'Los establecimientos aceptan mantener al día precios, horarios y disponibilidad, atender '
        'las reservas aceptadas y pagar a DEUNA la comisión acordada por cada cita completada, '
        'salvo cuando una promoción vigente la cubra.',
  ),
  (
    '7. Responsabilidad',
    'DEUNA hace lo posible por que la plataforma funcione sin interrupciones, pero no garantiza '
        'disponibilidad continua. DEUNA no responde por el servicio prestado por los '
        'establecimientos.',
  ),
  (
    '8. Ley aplicable',
    'Estos términos se rigen por las leyes de la República de Costa Rica, incluida la Ley de '
        'Promoción de la Competencia y Defensa Efectiva del Consumidor (Ley 7472).',
  ),
];

const _privacy = [
  (
    'Qué datos recogemos',
    'Nombre, correo, teléfono (opcional), tus reservas, reseñas y favoritos. Si das permiso, tu '
        'ubicación aproximada solo para mostrarte establecimientos cercanos: no la guardamos.',
  ),
  (
    'Para qué los usamos',
    'Para gestionar tu cuenta y tus reservas, avisarte de cambios y recordatorios de tus citas, y '
        'mejorar el servicio. Al reservar, el establecimiento ve tu nombre, tu teléfono y la nota '
        'que dejés, para poder atenderte.',
  ),
  (
    'Con quién los compartimos',
    'Con el establecimiento de cada reserva y con proveedores que nos ayudan a operar (envío de '
        'correos y alojamiento de fotos), que solo pueden usarlos para ese fin. No vendemos tus '
        'datos. En las reseñas públicas solo aparece tu nombre y la inicial de tu apellido.',
  ),
  (
    'Tus derechos',
    'Según la Ley 8968 de Protección de la Persona frente al Tratamiento de sus Datos Personales, '
        'podés acceder, rectificar y eliminar tus datos. Podés editar tu perfil o eliminar tu '
        'cuenta desde la app, o escribirnos al correo de contacto.',
  ),
  (
    'Seguridad',
    'Las contraseñas se guardan cifradas con un algoritmo de un solo sentido y las conexiones '
        'van cifradas (HTTPS). Los datos de pago no pasan por DEUNA.',
  ),
  (
    'Conservación',
    'Conservamos tus datos mientras tengas una cuenta. Al eliminarla, borramos tus datos '
        'personales; las reservas pasadas quedan sin datos que te identifiquen, para la '
        'contabilidad de los establecimientos.',
  ),
];
