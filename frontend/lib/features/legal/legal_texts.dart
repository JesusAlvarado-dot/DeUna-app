/// Textos legales de DEUNA.
///
/// IMPORTANTE: es una base redactada para DEUNA según la normativa de Costa Rica (Ley 7472 y su
/// reglamento, Decreto 37899-MEIC, con el capítulo de comercio electrónico; Ley 8968 de protección
/// de datos y su reglamento, Decreto 37554-JP). No es asesoría legal: debe revisarla una persona
/// abogada antes del lanzamiento (ver docs/legal/README.md).
///
/// Al cambiar un texto:
/// 1. Actualizá [legalUpdatedOn] y [legalVersion].
/// 2. Subí la misma versión en `backend/.../legal/LegalVersions.java` para que quede constancia de
///    qué versión aceptó cada persona.
/// 3. Avisá a las personas usuarias con al menos 15 días de anticipación (ver Términos, § 14).
library;

const legalVersion = '2026-12-07';
const legalUpdatedOn = '7 de diciembre de 2026';

/// Documentos legales publicados en la app y en la web.
enum LegalDocument {
  terms('/terminos', 'Términos y condiciones', 'Las reglas para usar DEUNA y reservar.'),
  privacy(
    '/privacidad',
    'Política de privacidad',
    'Qué datos tratamos, para qué, con quién y tus derechos.',
  ),
  community(
    '/normas-comunidad',
    'Normas de la comunidad',
    'Reseñas honestas y buen trato entre clientes y establecimientos.',
  ),
  business(
    '/terminos-establecimientos',
    'Términos para establecimientos',
    'Condiciones para barberías, salones de uñas y otros negocios que reciben reservas.',
  ),
  accountDeletion(
    '/eliminar-cuenta',
    'Eliminar tu cuenta',
    'Cómo borrar tu cuenta y qué pasa con tus datos.',
  );

  const LegalDocument(this.path, this.title, this.summary);

  final String path;
  final String title;
  final String summary;

  List<(String, String)> get sections => switch (this) {
    LegalDocument.terms => _terms,
    LegalDocument.privacy => _privacy,
    LegalDocument.community => _community,
    LegalDocument.business => _business,
    LegalDocument.accountDeletion => _accountDeletion,
  };
}

// Convención: los párrafos se separan con una línea en blanco y las listas empiezan con "• ".

const _terms = [
  (
    '1. Quiénes somos',
    'DEUNA es una plataforma digital que permite encontrar establecimientos de servicios '
        'personales en Costa Rica (hoy barberías y salones de uñas), comparar precios y reseñas, y reservar citas. '
        'Los datos del titular de DEUNA (nombre o razón social, cédula, domicilio y correo de '
        'contacto) aparecen al inicio de este documento.\n\n'
        'DEUNA actúa como intermediaria: no presta los servicios que se reservan. Cada '
        'establecimiento es responsable del servicio que ofrece, de su precio, su calidad, sus '
        'permisos de funcionamiento y del trato que da a sus clientes.',
  ),
  (
    '2. Aceptación',
    'Al crear una cuenta y marcar la casilla de aceptación, aceptás estos Términos, la Política '
        'de privacidad y las Normas de la comunidad. Esa aceptación electrónica tiene la misma '
        'validez que una firma en papel. Guardamos la fecha y la versión que aceptaste.\n\n'
        'Podés explorar establecimientos sin cuenta. Para reservar necesitás una.',
  ),
  (
    '3. Edad',
    'Para tener una cuenta necesitás ser mayor de 18 años. Si querés reservar para una persona '
        'menor de edad (por ejemplo, el corte de tu hijo), hacelo desde tu propia cuenta: vos sos '
        'quien reserva y responde por la cita.',
  ),
  (
    '4. Tu cuenta',
    '• Los datos que des deben ser verdaderos. Tenés que confirmar tu correo.\n'
        '• Tu contraseña es personal: no la compartas. Si creés que alguien entró a tu cuenta, '
        'cambiála y escribinos.\n'
        '• Podés editar tus datos o eliminar tu cuenta cuando quieras desde Perfil.',
  ),
  (
    '5. Cómo funciona una reserva',
    '• Al elegir servicio, profesional (barbero, manicurista…), día y hora, ese espacio queda '
        'apartado a tu nombre durante 10 minutos para que confirmes. Si no confirmás a tiempo, se libera.\n'
        '• Al confirmar, enviás una solicitud. La reserva queda firme cuando el establecimiento la '
        'acepta; te avisamos en la app y por correo. El establecimiento puede rechazarla.\n'
        '• Antes de la cita te enviamos un recordatorio y podés confirmar tu asistencia.\n'
        '• Si un horario está lleno, podés anotarte en la lista de espera: te avisamos si se '
        'libera, pero no garantiza el espacio.\n'
        '• "De una" te muestra los primeros espacios libres cerca de vos; funciona igual que una '
        'reserva normal.',
  ),
  (
    '6. Precios y pago',
    'Los precios y duraciones los publica cada establecimiento, en colones, y deben incluir los '
        'impuestos que correspondan. El establecimiento debe respetar el precio que se mostraba '
        'cuando hiciste la reserva, salvo que pidas servicios adicionales en el lugar.\n\n'
        'El pago se hace directamente en el establecimiento. DEUNA no cobra a los clientes por '
        'reservar ni recibe pagos de tarjetas a través de la app.',
  ),
  (
    '7. Cancelaciones y ausencias',
    '• Podés cancelar una cita desde "Mis reservas" antes de su hora de inicio, sin costo.\n'
        '• Si sabés que no vas a llegar, cancelá lo antes posible: ese espacio lo puede usar otra '
        'persona.\n'
        '• Si no llegás a una cita aceptada, el establecimiento puede marcarla como ausencia. Los '
        'establecimientos ven cuántas ausencias tenés en DEUNA al recibir tus solicitudes, y las ausencias '
        'repetidas pueden llevar a que rechacen tus reservas o a que limitemos tu cuenta.\n'
        '• Si el establecimiento cancela, te avisamos de inmediato.',
  ),
  (
    '8. Reseñas',
    'Solo podés reseñar una cita que el establecimiento marcó como completada. Las reseñas '
        'deben cumplir las Normas de la comunidad. Al publicar una reseña nos autorizás a mostrarla '
        'en DEUNA junto a tu nombre y la inicial de tu apellido.',
  ),
  (
    '9. Uso correcto',
    'No está permitido:\n'
        '• Hacer reservas falsas o apartar espacios sin intención de usarlos.\n'
        '• Suplantar a otra persona o crear cuentas con datos ajenos.\n'
        '• Publicar contenido ofensivo, discriminatorio, ilegal o que exponga datos de otras '
        'personas.\n'
        '• Copiar de forma masiva la información de DEUNA, atacar la plataforma o intentar entrar a '
        'cuentas o datos ajenos.',
  ),
  (
    '10. Propiedad intelectual',
    'La marca DEUNA, el diseño y el software de la plataforma pertenecen a su titular. Las fotos, '
        'nombres y descripciones de cada establecimiento pertenecen a ese establecimiento, que nos '
        'autoriza a mostrarlos.',
  ),
  (
    '11. Disponibilidad y responsabilidad',
    'Trabajamos para que DEUNA funcione sin interrupciones y para que la información sea correcta, '
        'pero puede haber fallas, mantenimientos o datos que el establecimiento no actualizó.\n\n'
        'DEUNA responde por el funcionamiento de la plataforma según la Ley 7472 de Promoción de la '
        'Competencia y Defensa Efectiva del Consumidor. El servicio contratado en el '
        'establecimiento es responsabilidad de ese establecimiento. Nada en estos Términos limita '
        'los derechos que te da la ley como persona consumidora.',
  ),
  (
    '12. Suspensión',
    'Podemos suspender o cerrar una cuenta que incumpla estos Términos o las Normas de la '
        'comunidad, de forma proporcional a la falta. Te avisaremos el motivo por correo y podrás '
        'responder.',
  ),
  (
    '13. Consultas y reclamos',
    'Escribinos al correo de contacto que aparece arriba: respondemos en un máximo de 5 días '
        'hábiles. Si el problema es con un establecimiento, te ayudamos a comunicarte con él.\n\n'
        'Como persona consumidora también podés acudir a la Dirección de Apoyo al Consumidor del '
        'Ministerio de Economía, Industria y Comercio (MEIC).',
  ),
  (
    '14. Cambios a estos Términos',
    'Si cambiamos estos Términos te avisaremos en la app y por correo al menos 15 días antes de '
        'que rijan. Si no estás de acuerdo, podés eliminar tu cuenta. Los cambios no afectan las '
        'reservas ya hechas.',
  ),
  (
    '15. Ley aplicable',
    'Estos Términos se rigen por las leyes de la República de Costa Rica. Cualquier conflicto se '
        'resolverá ante los tribunales de Costa Rica, sin perjuicio de tu derecho a acudir a las '
        'instancias de protección al consumidor.',
  ),
];

const _privacy = [
  (
    '1. Responsable',
    'El responsable de la base de datos de DEUNA es su titular, cuyos datos aparecen al inicio de '
        'este documento. Tratamos tus datos según la Ley 8968 de Protección de la Persona frente '
        'al Tratamiento de sus Datos Personales y su reglamento.',
  ),
  (
    '2. Qué datos tratamos',
    '• Cuenta: nombre, correo, teléfono (opcional) y contraseña (guardada cifrada de un solo '
        'sentido: nadie puede leerla, ni siquiera nosotros).\n'
        '• Reservas: establecimiento, servicio, profesional, fecha, hora, estado, notas que escribas, '
        'asistencia o ausencias, lista de espera y favoritos.\n'
        '• Reseñas que publiques.\n'
        '• Avisos que te enviamos dentro de la app.\n'
        '• Ubicación: solo si das permiso, para ordenar los establecimientos por distancia. Se '
        'envía en el momento de la búsqueda y no se guarda en tu cuenta.\n'
        '• Datos técnicos: dirección IP y datos básicos de las conexiones, para proteger la '
        'plataforma de abusos.\n\n'
        'No pedimos datos sensibles (salud, religión, origen étnico, etc.) ni datos de tarjetas.',
  ),
  (
    '3. Para qué los usamos',
    '• Crear y proteger tu cuenta.\n'
        '• Gestionar tus reservas y enviarte avisos: solicitud enviada, aceptada o rechazada, '
        'recordatorios, cambios y espacios liberados de tu lista de espera.\n'
        '• Mostrar tus reseñas públicamente.\n'
        '• Atender consultas y reclamos.\n'
        '• Cumplir obligaciones legales y prevenir fraudes.\n'
        '• Mejorar DEUNA con estadísticas agregadas que no te identifican.\n\n'
        'No usamos tus datos para publicidad ni los vendemos. Si algún día queremos enviarte '
        'promociones, te pediremos un consentimiento aparte, que podrás retirar cuando quieras.',
  ),
  (
    '4. Base del tratamiento',
    'Tratamos tus datos con tu consentimiento, que das al crear la cuenta, y porque son '
        'necesarios para darte el servicio que pedís (tus reservas). Podés retirar tu '
        'consentimiento eliminando tu cuenta.',
  ),
  (
    '5. Con quién los compartimos',
    '• Con el establecimiento de cada reserva: ve tu nombre, tu teléfono, la nota que '
        'escribiste y cuántas veces no llegaste a una cita reservada por DEUNA, solo para '
        'atenderte. No ve tu correo. Debe tratar esos datos con confidencialidad.\n'
        '• Con proveedores que nos ayudan a operar y solo pueden usar los datos para eso:\n'
        '   – Brevo (Francia): envío de correos.\n'
        '   – Cloudinary (servidores en Estados Unidos): almacenamiento de las fotos de los '
        'establecimientos.\n'
        '   – El proveedor del servidor donde se aloja DEUNA.\n'
        '   – OpenStreetMap: el mapa se carga desde sus servidores, que reciben tu dirección IP.\n'
        '• Con autoridades, solo cuando una ley o una orden judicial lo exija.\n\n'
        'Algunos de estos proveedores están fuera de Costa Rica. Al aceptar esta política '
        'consentís esa transferencia; solo elegimos proveedores con medidas de seguridad '
        'adecuadas.',
  ),
  (
    '6. Qué es público',
    'Tus reseñas, con tu nombre y la inicial de tu apellido. El resto de tus datos no es público.',
  ),
  (
    '7. Cuánto tiempo los guardamos',
    '• Mientras tengas una cuenta.\n'
        '• Al eliminar tu cuenta borramos tu nombre, correo, teléfono, contraseña, favoritos, '
        'avisos y las notas de tus reservas. Tus reservas '
        'pasadas y tus reseñas quedan a nombre de "Usuario eliminado", sin datos que te '
        'identifiquen, porque los establecimientos las necesitan para su contabilidad y sus '
        'estadísticas.\n'
        '• Los registros de seguridad (dirección IP, qué se pidió, cuándo y por qué se marcó como '
        'sospechoso) se borran a los 90 días. Los usamos solo para detectar y frenar ataques.\n'
        '• Las copias de seguridad se borran solas a los 14 días, así que tus datos pueden quedar '
        'en ellas hasta ese plazo.',
  ),
  (
    '8. Tus derechos',
    'Según la Ley 8968 tenés derecho a:\n'
        '• Acceder a tus datos y saber cómo los usamos.\n'
        '• Rectificarlos si están mal o incompletos.\n'
        '• Pedir que los eliminemos.\n'
        '• Retirar tu consentimiento.\n\n'
        'Podés editar tu perfil y eliminar tu cuenta desde la app. Para lo demás, escribinos al '
        'correo de contacto desde el correo de tu cuenta: es gratis y respondemos en un máximo de 5 '
        'días hábiles.\n\n'
        'Si creés que no respetamos tus derechos, podés presentar una denuncia ante la Agencia de '
        'Protección de Datos de los Habitantes (PRODHAB).',
  ),
  (
    '9. Seguridad',
    '• Conexiones cifradas (HTTPS).\n'
        '• Contraseñas cifradas de un solo sentido.\n'
        '• Sesiones con vencimiento y límites de intentos para frenar ataques.\n'
        '• Cada establecimiento solo puede ver sus propias reservas.\n'
        '• Copias de seguridad diarias.\n\n'
        'Si ocurre un incidente que afecte tus datos, te avisaremos sin demora y lo informaremos a '
        'la PRODHAB como pide la ley.',
  ),
  (
    '10. Almacenamiento en tu dispositivo',
    'DEUNA no usa cookies de publicidad ni de seguimiento. Solo guarda en tu teléfono o navegador '
        'la sesión iniciada, para que no tengas que entrar cada vez. Al cerrar sesión se borra.',
  ),
  (
    '11. Menores de edad',
    'DEUNA no está dirigida a menores de 18 años y no les permite crear cuentas. Si una persona '
        'adulta reserva para un menor, solo guardamos los datos de la persona adulta.',
  ),
  (
    '12. Cambios',
    'Si cambiamos esta política te avisaremos en la app y por correo antes de que rija. Si el '
        'cambio requiere un nuevo consentimiento, te lo pediremos.',
  ),
];

const _community = [
  (
    'Para qué existen estas normas',
    'Las reseñas sirven para que cada persona elija bien y para que los buenos establecimientos '
        'se destaquen. Solo funcionan si son reales y respetuosas.',
  ),
  (
    'Reseñas',
    '• Solo se puede reseñar una cita que el establecimiento marcó como completada.\n'
        '• Contá tu experiencia real: el servicio, la puntualidad, el trato, la limpieza.\n'
        '• No insultes, amenaces ni discrimines (por género, origen, orientación, religión, '
        'apariencia o cualquier otra condición).\n'
        '• No publiques datos personales de nadie (teléfonos, direcciones, nombres completos de '
        'otras personas).\n'
        '• No publiques reseñas a cambio de pagos, descuentos o favores, ni reseñas de tu propio '
        'negocio o de la competencia.\n'
        '• No incluyas publicidad ni enlaces.',
  ),
  (
    'Establecimientos',
    '• No pueden ofrecer beneficios a cambio de reseñas ni presionar a nadie para que cambie o '
        'borre la suya.\n'
        '• Deben marcar como completadas solo las citas que se hicieron, y como ausencias solo '
        'las de personas que de verdad no llegaron.\n'
        '• Deben tratar con respeto a cada cliente, sin discriminación.',
  ),
  (
    'Clientes',
    '• Reservá solo cuando pensés ir y cancelá a tiempo si no podés.\n'
        '• Llegá puntual y tratá con respeto al personal.',
  ),
  (
    'Cómo reportar',
    'Si una reseña o un comportamiento no cumple estas normas, escribinos al correo de contacto '
        'con el nombre del establecimiento y la fecha. Lo revisamos en un máximo de 5 días '
        'hábiles.',
  ),
  (
    'Qué hacemos ante una falta',
    'Según la gravedad, podemos ocultar o retirar la reseña, advertir a la persona o al '
        'establecimiento, limitar funciones o suspender la cuenta. No retiramos reseñas negativas '
        'solo por ser negativas: si son reales y cumplen estas normas, se quedan.',
  ),
];

const _business = [
  (
    '1. Alcance',
    'Estos Términos aplican a los establecimientos (barberías, salones de uñas y otros negocios) que reciben '
        'reservas por DEUNA y a la persona que administra su panel. Se complementan con el acuerdo '
        'comercial firmado con DEUNA, que fija la comisión y la forma de pago; si hay diferencias, '
        'manda el acuerdo comercial.',
  ),
  (
    '2. Registro y aprobación',
    'DEUNA registra cada establecimiento y lo aprueba antes de publicarlo. Quien lo administra '
        'declara que tiene autorización para representarlo y que el negocio cuenta con los '
        'permisos que exige la ley (permiso sanitario de funcionamiento, patente municipal y '
        'demás).',
  ),
  (
    '3. Información publicada',
    'El establecimiento es responsable de que su información sea verdadera y esté al día: nombre, '
        'dirección, horario, servicios, precios en colones con impuestos incluidos, duraciones, '
        'equipo y fotos.\n\n'
        'Antes de publicar el nombre o la foto de una persona de su equipo, debe contar con su '
        'consentimiento. Solo puede subir fotos propias o que tenga derecho a usar, y autoriza a '
        'DEUNA a mostrarlas en la plataforma y en su promoción mientras el establecimiento esté '
        'activo.',
  ),
  (
    '4. Reservas',
    '• Responder las solicitudes a tiempo (aceptar o rechazar).\n'
        '• Atender las reservas aceptadas al precio publicado al momento de reservar.\n'
        '• Si tiene que cancelar, hacerlo desde el panel y lo antes posible: DEUNA avisa al cliente.\n'
        '• Marcar cada cita como completada o como ausencia según lo que realmente pasó. Las '
        'reseñas y la comisión dependen de ese registro.',
  ),
  (
    '5. Comisión',
    '• DEUNA cobra una comisión por cada cita completada que se reservó por la plataforma, '
        'calculada sobre el precio del servicio. El porcentaje vigente se fija en el acuerdo '
        'comercial y se muestra en el panel.\n'
        '• No hay comisión por citas canceladas, rechazadas o marcadas como ausencia.\n'
        '• Las promociones (por ejemplo, la de establecimientos fundadores) cubren la comisión '
        'según sus propias condiciones y límites, que se informan por escrito.\n'
        '• DEUNA emite factura electrónica por las comisiones. La periodicidad y el plazo de pago '
        'se fijan en el acuerdo comercial.\n'
        '• Cambios en el porcentaje se avisan con al menos 30 días de anticipación y no afectan '
        'citas ya reservadas.',
  ),
  (
    '6. Datos de los clientes',
    'El establecimiento recibe datos de sus clientes (nombre, teléfono, notas de la reserva y '
        'cantidad de ausencias en DEUNA) solo para atender sus reservas. Debe:\n'
        '• Usarlos únicamente para eso y no enviar publicidad sin consentimiento del cliente.\n'
        '• No copiarlos a otras bases de datos ni compartirlos con terceros.\n'
        '• Proteger el acceso a su cuenta del panel.\n'
        '• Avisar a DEUNA de inmediato si sospecha un acceso indebido.\n\n'
        'Todo según la Ley 8968 de protección de datos personales.',
  ),
  (
    '7. Reseñas y conducta',
    'El establecimiento acepta las Normas de la comunidad. No puede manipular reseñas ni ofrecer '
        'beneficios a cambio de ellas. Puede escribirnos si cree que una reseña incumple las normas.',
  ),
  (
    '8. Suspensión y baja',
    'DEUNA puede pausar o retirar un establecimiento por información falsa, quejas graves y '
        'reiteradas, manipulación de reseñas, falta de pago de comisiones o incumplimiento de '
        'estos Términos, avisándole el motivo. El establecimiento puede darse de baja cuando '
        'quiera con aviso por escrito; las comisiones de citas ya completadas siguen siendo '
        'exigibles.',
  ),
  (
    '9. Responsabilidad',
    'DEUNA es una plataforma de reservas: no garantiza un número mínimo de clientes. Cada parte '
        'responde por sus propias obligaciones: DEUNA por el funcionamiento de la plataforma y el '
        'establecimiento por los servicios que presta, su personal y su local.',
  ),
  (
    '10. Cambios y ley aplicable',
    'Los cambios a estos Términos se avisan con al menos 30 días de anticipación. Se rigen por las '
        'leyes de Costa Rica.',
  ),
];

const _accountDeletion = [
  (
    'Desde la app',
    '1. Entrá a DEUNA con tu cuenta.\n'
        '2. Abrí Perfil y tocá "Eliminar mi cuenta".\n'
        '3. Escribí tu contraseña para confirmar.\n\n'
        'La cuenta se elimina en ese momento y se cierra la sesión.',
  ),
  (
    'Sin acceso a la app',
    'Escribinos al correo de contacto desde el correo de tu cuenta, pidiendo eliminarla. Lo '
        'hacemos en un máximo de 5 días hábiles y te confirmamos por correo.',
  ),
  (
    'Qué se borra',
    '• Tu nombre, correo, teléfono y contraseña.\n'
        '• Tus favoritos, tu lista de espera, tus avisos y las notas de tus reservas.\n'
        '• Tus reservas pendientes se cancelan y el establecimiento recibe el aviso.',
  ),
  (
    'Qué se conserva',
    'Tus citas pasadas y tus reseñas quedan a nombre de "Usuario eliminado", sin datos que te '
        'identifiquen, para la contabilidad y las estadísticas de los establecimientos. Las copias '
        'de seguridad se borran solas a los 14 días.',
  ),
  (
    'Cuentas de establecimientos',
    'Para dar de baja un establecimiento, escribinos al correo de contacto. Las comisiones de '
        'citas ya completadas siguen siendo exigibles.',
  ),
];
