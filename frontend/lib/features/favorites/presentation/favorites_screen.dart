import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/data/providers.dart';
import '../../../core/location/location_service.dart';
import '../../../core/models/models.dart';
import '../../../core/network/deuna_api.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/common.dart';
import '../../explore/presentation/business_card.dart';

final _favoritesProvider = FutureProvider.autoDispose<List<BusinessSummary>>((ref) async {
  ref.watch(favoriteIdsProvider); // recarga al marcar o desmarcar
  final location = ref.watch(userLocationProvider).value;
  return ref.watch(deunaApiProvider).favorites(lat: location?.latitude, lng: location?.longitude);
});

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(_favoritesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Favoritos')),
      body: favorites.when(
        skipLoadingOnRefresh: true,
        skipLoadingOnReload: true,
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(_favoritesProvider)),
        data: (list) => list.isEmpty
            ? MessageView(
                icon: Icons.favorite_border_rounded,
                title: 'Sin favoritos todavía',
                message: 'Tocá el corazón de una barbería para tenerla a mano.',
                action: FilledButton(
                  onPressed: () => context.go(AppRoutes.explore),
                  child: const Text('Explorar'),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: DeunaSpace.lg),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: DeunaSpace.lg),
                itemBuilder: (_, i) => ContentWidth(child: BusinessCard(business: list[i])),
              ),
      ),
    );
  }
}
