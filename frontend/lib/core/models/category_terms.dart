import 'package:flutter/material.dart';

import 'models.dart';

/// Palabras, ícono y tipos de servicio de cada categoría de negocio.
///
/// La app habla de "barbería" y "barbero" o de "salón de uñas" y "manicurista" según la
/// categoría; donde no hay una categoría concreta usa los términos generales ([general]).
/// Para sumar una categoría: agregarla aquí, sus [ServiceKind] y activarla en la base.
class CategoryTerms {
  const CategoryTerms({
    required this.slug,
    required this.place,
    required this.places,
    required this.thePlace,
    required this.staff,
    required this.staffPlural,
    required this.icon,
    required this.kinds,
    required this.quickKinds,
    required this.lastVisit,
    required this.noteHint,
    required this.quickTitle,
    this.feminine = false,
  });

  /// Slug en la API (`barberia`, `unas`); vacío en [general].
  final String slug;

  /// "barbería" / "salón de uñas".
  final String place;

  /// "barberías" / "salones de uñas".
  final String places;

  /// Con artículo: "la barbería" / "el salón".
  final String thePlace;

  /// "barbero" / "manicurista".
  final String staff;

  /// "barberos" / "manicuristas".
  final String staffPlural;

  final IconData icon;

  /// Tipos de servicio que puede usar un negocio de esta categoría (incluye "Otro").
  final List<ServiceKind> kinds;

  /// Tipos que se ofrecen en "De una", en orden.
  final List<ServiceKind> quickKinds;

  /// "tu último corte" / "tu última cita".
  final String lastVisit;

  /// Ejemplo para la nota de la reserva.
  final String noteHint;

  /// Título de la tarjeta "De una": "¿Corte ya? De una."
  final String quickTitle;

  /// "la barbería" (femenino) / "el salón" (masculino): para concordar adjetivos.
  final bool feminine;

  /// "todas las barberías" / "todos los salones de uñas".
  String get allPlaces => feminine ? 'todas las $places' : 'todos los $places';

  /// "registrada" / "registrado".
  String agree(String stem) => feminine ? '${stem}a' : '${stem}o';

  static const barberia = CategoryTerms(
    slug: 'barberia',
    place: 'barbería',
    places: 'barberías',
    thePlace: 'la barbería',
    staff: 'barbero',
    staffPlural: 'barberos',
    icon: Icons.content_cut_rounded,
    kinds: [
      ServiceKind.corte,
      ServiceKind.fade,
      ServiceKind.corteBarba,
      ServiceKind.barba,
      ServiceKind.nino,
      ServiceKind.otro,
    ],
    quickKinds: [
      ServiceKind.corte,
      ServiceKind.fade,
      ServiceKind.corteBarba,
      ServiceKind.barba,
      ServiceKind.nino,
    ],
    lastVisit: 'tu último corte',
    noteHint: 'Ej.: fade bajo, dejar largo arriba',
    quickTitle: '¿Corte ya? De una.',
    feminine: true,
  );

  static const unas = CategoryTerms(
    slug: 'unas',
    place: 'salón de uñas',
    places: 'salones de uñas',
    thePlace: 'el salón',
    staff: 'manicurista',
    staffPlural: 'manicuristas',
    icon: Icons.back_hand_outlined,
    kinds: [
      ServiceKind.manicura,
      ServiceKind.semipermanente,
      ServiceKind.acrilicas,
      ServiceKind.pedicura,
      ServiceKind.maniPedi,
      ServiceKind.otro,
    ],
    quickKinds: [
      ServiceKind.manicura,
      ServiceKind.semipermanente,
      ServiceKind.pedicura,
      ServiceKind.acrilicas,
    ],
    lastVisit: 'tu última cita',
    noteHint: 'Ej.: francés, tono nude, uñas cortas',
    quickTitle: '¿Uñas ya? De una.',
  );

  /// Sin categoría concreta (listas mezcladas, avisos generales).
  static const general = CategoryTerms(
    slug: '',
    place: 'negocio',
    places: 'negocios',
    thePlace: 'el negocio',
    staff: 'profesional',
    staffPlural: 'equipo',
    icon: Icons.storefront_outlined,
    kinds: ServiceKind.values,
    quickKinds: [],
    lastVisit: 'tu última cita',
    noteHint: 'Algo que el negocio deba saber',
    quickTitle: '¿Lo ocupás ya? De una.',
  );

  /// Categorías con negocios en DEUNA hoy, en el orden en que se muestran.
  static const active = [barberia, unas];

  static CategoryTerms of(String? slug) => switch (slug) {
    'barberia' => barberia,
    'unas' => unas,
    _ => general,
  };

  /// Primera letra en mayúscula: "Barbería", "Manicurista".
  static String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
