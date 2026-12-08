import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/providers.dart';
import '../../../core/format/formatters.dart';
import '../../../core/location/location_service.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/deuna_logo.dart';
import '../../auth/application/session_controller.dart';
import '../../auth/presentation/account_screens.dart';
import '../../notifications/notifications_screen.dart';
import '../application/explore_controller.dart';
import 'explore_highlights.dart';
import 'business_card.dart';

/// Inicio: buscador, ubicación, categorías, orden/filtros y listado de negocios cercanos.
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _search.text = ref.read(exploreFiltersProvider).query;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      ref.read(exploreFiltersProvider.notifier).setQuery(value);
    });
    setState(() {});
  }

  Future<void> _refresh() async {
    ref.invalidate(exploreResultsProvider);
    await ref.read(exploreResultsProvider.future).catchError((_) => <BusinessSummary>[]);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final location = ref.watch(userLocationProvider);
    final filters = ref.watch(exploreFiltersProvider);
    final results = ref.watch(exploreResultsProvider);
    final demo = ref.watch(appInfoProvider).value?.demoMode ?? false;
    final terms = filters.terms;
    final text = Theme.of(context).textTheme;
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 1100 ? 3 : (width >= Breakpoints.tablet ? 2 : 1);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: ContentWidth(
                  maxWidth: Breakpoints.maxContent,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: DeunaSpace.lg),
                      Row(
                        children: [
                          if (!Breakpoints.isWide(context)) const DeunaLogo(size: 24),
                          const Spacer(),
                          _LocationChip(location: location),
                          const NotificationsBell(),
                        ],
                      ),
                      const SizedBox(height: DeunaSpace.xl),
                      Text(
                        user == null ? '¿Qué ocupás hoy?' : '¡Hola, ${user.firstName}!',
                        style: text.headlineLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${CategoryTerms.cap(terms.places)} cerca de vos, con precios y reseñas '
                        'reales.',
                        style: text.bodyLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: DeunaSpace.lg),
                      TextField(
                        controller: _search,
                        onChanged: _onQueryChanged,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Buscar ${terms.place}, servicio o zona',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _search.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Limpiar búsqueda',
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () {
                                    _search.clear();
                                    _onQueryChanged('');
                                  },
                                ),
                        ),
                      ),
                      const SizedBox(height: DeunaSpace.lg),
                      const SizedBox(height: DeunaSpace.md),
                      const VerifyEmailBanner(),
                      const SizedBox(height: DeunaSpace.md),
                      const DeUnaCard(),
                      const RebookCard(),
                      const SizedBox(height: DeunaSpace.lg),
                      const _CategoryStrip(),
                      if (demo) ...[const SizedBox(height: DeunaSpace.lg), const DemoBanner()],
                      const SizedBox(height: DeunaSpace.lg),
                      _SortAndFilters(filters: filters),
                      const SizedBox(height: DeunaSpace.lg),
                    ],
                  ),
                ),
              ),
              ...results.when(
                skipLoadingOnRefresh: true,
                data: (list) => list.isEmpty
                    ? [
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: _EmptyResults(filters: filters),
                        ),
                      ]
                    : [
                        SliverToBoxAdapter(
                          child: ContentWidth(
                            maxWidth: Breakpoints.maxContent,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: DeunaSpace.md),
                              child: Text(
                                '${list.length} ${list.length == 1 ? terms.place : terms.places}'
                                ' a menos de ${filters.radiusKm} km',
                                style: text.titleSmall,
                              ),
                            ),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: ContentWidth(
                            maxWidth: Breakpoints.maxContent,
                            child: _ResultsGrid(items: list, columns: columns),
                          ),
                        ),
                        const SliverToBoxAdapter(child: SizedBox(height: DeunaSpace.xxl)),
                      ],
                loading: () => [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: LoadingView(message: 'Buscando ${terms.places} cerca…'),
                  ),
                ],
                error: (e, _) => [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: ErrorView(
                      error: e,
                      onRetry: () => ref.invalidate(exploreResultsProvider),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultsGrid extends StatelessWidget {
  const _ResultsGrid({required this.items, required this.columns});

  final List<BusinessSummary> items;
  final int columns;

  @override
  Widget build(BuildContext context) {
    if (columns == 1) {
      return Column(
        children: [
          for (final b in items)
            Padding(
              padding: const EdgeInsets.only(bottom: DeunaSpace.lg),
              child: BusinessCard(business: b),
            ),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = DeunaSpace.lg;
        final itemWidth = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final b in items)
              SizedBox(
                width: itemWidth,
                child: BusinessCard(business: b),
              ),
          ],
        );
      },
    );
  }
}

class _LocationChip extends ConsumerWidget {
  const _LocationChip({required this.location});

  final AsyncValue<UserLocation> location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, label) = location.when(
      data: (l) => l.isPrecise
          ? (Icons.my_location_rounded, 'Cerca de vos')
          : (Icons.location_searching_rounded, 'San José (aprox.)'),
      loading: () => (Icons.location_searching_rounded, 'Ubicando…'),
      error: (_, _) => (Icons.location_disabled_rounded, 'Sin ubicación'),
    );
    final reason = location.value?.reason;
    return Tooltip(
      message: reason == null ? 'Actualizar ubicación' : '$reason Tocá para intentar de nuevo.',
      child: ActionChip(
        avatar: Icon(icon, size: 18, color: scheme.primary),
        label: Text(label),
        onPressed: () => ref.invalidate(userLocationProvider),
      ),
    );
  }
}

class _CategoryStrip extends ConsumerWidget {
  const _CategoryStrip();

  static const _icons = {
    'content_cut': Icons.content_cut_rounded,
    'face': Icons.face_retouching_natural,
    'back_hand': Icons.back_hand_outlined,
    'spa': Icons.spa_outlined,
    'local_car_wash': Icons.local_car_wash_outlined,
    'build': Icons.build_outlined,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(categoriesProvider).value ?? const <Category>[];
    if (all.isEmpty) return const SizedBox(height: 40);
    // Primero las disponibles (barberías, uñas); después las que llegan pronto.
    final categories = [...all.where((c) => c.active), ...all.where((c) => !c.active)];
    final selected = ref.watch(exploreFiltersProvider.select((f) => f.category));
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final c = categories[i];
          final isSelected = c.slug == selected;
          return FilterChip(
            selected: isSelected,
            showCheckmark: false,
            avatar: Icon(
              _icons[c.icon] ?? Icons.storefront_outlined,
              size: 18,
              color: isSelected ? scheme.surface : scheme.onSurfaceVariant,
            ),
            // Estilo explícito: en un FilterChip seleccionado el tema no aclara la etiqueta y
            // quedaría negra sobre el fondo tinta.
            label: Text(
              c.active ? c.name : '${c.name} · pronto',
              style: isSelected ? TextStyle(color: scheme.surface) : null,
            ),
            tooltip: c.active ? 'Ver ${c.name.toLowerCase()}' : null,
            onSelected: c.active
                ? (_) => ref.read(exploreFiltersProvider.notifier).setCategory(c.slug)
                : (_) => showSnack(context, '${c.name} llegan pronto a DEUNA.'),
          );
        },
      ),
    );
  }
}

class _SortAndFilters extends ConsumerWidget {
  const _SortAndFilters({required this.filters});

  final ExploreFilters filters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(exploreFiltersProvider.notifier);
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          ActionChip(
            avatar: const Icon(Icons.tune_rounded, size: 18),
            label: Text(filters.activeCount == 0 ? 'Filtros' : 'Filtros (${filters.activeCount})'),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => _FiltersSheet(initial: filters),
            ),
          ),
          const SizedBox(width: 8),
          for (final option in SortOption.values) ...[
            ChoiceChip(
              label: Text(option.label),
              selected: filters.sort == option,
              onSelected: (_) => notifier.setSort(option),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _FiltersSheet extends ConsumerStatefulWidget {
  const _FiltersSheet({required this.initial});

  final ExploreFilters initial;

  @override
  ConsumerState<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends ConsumerState<_FiltersSheet> {
  static const _prices = [3000, 4000, 5000, 7000];
  static const _ratings = [4.0, 4.5];

  late int? _maxPrice = widget.initial.maxPrice;
  late double? _minRating = widget.initial.minRating;
  late int _radius = widget.initial.radiusKm;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Filtros', style: text.headlineSmall),
            const SizedBox(height: DeunaSpace.lg),
            Text('Precio desde (máximo)', style: text.titleSmall),
            const SizedBox(height: DeunaSpace.sm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Cualquiera'),
                  selected: _maxPrice == null,
                  onSelected: (_) => setState(() => _maxPrice = null),
                ),
                for (final p in _prices)
                  ChoiceChip(
                    label: Text('Hasta ${formatColones(p)}'),
                    selected: _maxPrice == p,
                    onSelected: (_) => setState(() => _maxPrice = p),
                  ),
              ],
            ),
            const SizedBox(height: DeunaSpace.lg),
            Text('Calificación mínima', style: text.titleSmall),
            const SizedBox(height: DeunaSpace.sm),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Cualquiera'),
                  selected: _minRating == null,
                  onSelected: (_) => setState(() => _minRating = null),
                ),
                for (final r in _ratings)
                  ChoiceChip(
                    avatar: const Icon(Icons.star_rounded, size: 16, color: DeunaColors.star),
                    label: Text('${formatRating(r)} o más'),
                    selected: _minRating == r,
                    onSelected: (_) => setState(() => _minRating = r),
                  ),
              ],
            ),
            const SizedBox(height: DeunaSpace.lg),
            Text('Distancia: hasta $_radius km', style: text.titleSmall),
            Slider(
              value: _radius.toDouble(),
              min: 2,
              max: 100,
              divisions: 49,
              label: '$_radius km',
              onChanged: (v) => setState(() => _radius = v.round()),
            ),
            const SizedBox(height: DeunaSpace.md),
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() {
                    _maxPrice = null;
                    _minRating = null;
                    _radius = 25;
                  }),
                  child: const Text('Limpiar'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () {
                    final notifier = ref.read(exploreFiltersProvider.notifier);
                    notifier.setFilters(maxPrice: _maxPrice, minRating: _minRating);
                    notifier.setRadius(_radius);
                    Navigator.pop(context);
                  },
                  child: const Text('Ver resultados'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyResults extends ConsumerWidget {
  const _EmptyResults({required this.filters});

  final ExploreFilters filters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(exploreFiltersProvider.notifier);
    final hasFilters = filters.activeCount > 0;
    final searching = filters.query.isNotEmpty;
    return MessageView(
      icon: Icons.search_off_rounded,
      title: hasFilters || searching
          ? 'Nada coincide con tu búsqueda'
          : 'No hay ${filters.terms.places} a menos de ${filters.radiusKm} km',
      message: hasFilters
          ? 'Probá con menos filtros.'
          : searching
          ? 'Probá con otra palabra o una zona cercana.'
          : 'Por ahora DEUNA está en la Gran Área Metropolitana. Ampliá la distancia para ver más.',
      action: hasFilters
          ? OutlinedButton(
              onPressed: () => notifier.setFilters(),
              child: const Text('Quitar filtros'),
            )
          : searching
          ? null
          : FilledButton(
              onPressed: () => notifier.setRadius(100),
              child: const Text('Buscar hasta 100 km'),
            ),
    );
  }
}
