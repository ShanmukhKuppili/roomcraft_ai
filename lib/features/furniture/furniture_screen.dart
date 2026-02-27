import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shimmer/shimmer.dart';

import '../../core/models/furniture_model.dart';
import '../../core/widgets/error_widget.dart';
import '../ar/model_viewer_screen.dart';
import 'models/furniture_item.dart';
import 'providers/furniture_provider.dart';
import 'widgets/furniture_grid_item.dart';

/// Furniture catalog with search, category/style filters, shimmer loading,
/// favorites, Hero animation, and tap-to-3D navigation.
class FurnitureScreen extends ConsumerWidget {
  const FurnitureScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filteredAsync = ref.watch(filteredFurnitureProvider);
    final categories = ref.watch(furnitureCategoriesProvider);
    final styles = ref.watch(furnitureStylesProvider);
    final selectedCategory = ref.watch(furnitureCategoryProvider);
    final selectedStyle = ref.watch(furnitureStyleProvider);
    final favoriteIds = ref.watch(favoriteFurnitureIdsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Furniture'),
        actions: [
          // Favorites filter toggle
          IconButton(
            icon: Icon(
              favoriteIds.isEmpty ? Icons.favorite_border : Icons.favorite,
              color: favoriteIds.isEmpty ? null : Colors.redAccent,
            ),
            tooltip: 'Favorites',
            onPressed: () {
              HapticFeedback.lightImpact();
              // TODO: navigate to favorites filter
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Search Bar ────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: SearchBar(
              hintText: 'Search furniture…',
              leading: const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(Icons.search),
              ),
              onChanged: (v) =>
                  ref.read(furnitureSearchProvider.notifier).state = v,
              elevation: WidgetStatePropertyAll(0),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),

          // ── Category Filter ───────────────────────────────
          if (categories.isNotEmpty)
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  _FilterChip(
                    label: 'All',
                    selected: selectedCategory == null,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(furnitureCategoryProvider.notifier).state = null;
                    },
                  ),
                  ...categories.map(
                    (cat) => _FilterChip(
                      label: _capitalize(cat),
                      selected: selectedCategory == cat,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref.read(furnitureCategoryProvider.notifier).state =
                            cat;
                      },
                    ),
                  ),
                ],
              ),
            ),

          // ── Style Filter ──────────────────────────────────
          if (styles.isNotEmpty)
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  ...styles.map(
                    (style) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: ChoiceChip(
                        label: Text(
                          _capitalize(style),
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: selectedStyle == style,
                        visualDensity: VisualDensity.compact,
                        onSelected: (selected) {
                          HapticFeedback.selectionClick();
                          ref.read(furnitureStyleProvider.notifier).state =
                              selected ? style : null;
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 4),

          // ── Grid Content ──────────────────────────────────
          Expanded(
            child: filteredAsync.when(
              loading: () => _buildShimmerGrid(),
              error: (err, _) => ErrorWidgetReusable(
                message: err.toString(),
                onRetry: () => ref.invalidate(furnitureProvider),
              ),
              data: (items) => items.isEmpty
                  ? _buildEmptyState(context)
                  : _buildGridView(context, ref, items, favoriteIds),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGridView(
    BuildContext context,
    WidgetRef ref,
    List<FurnitureItem> items,
    Set<String> favoriteIds,
  ) {
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.72,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return FurnitureGridItem(
          item: item,
          isFavorite: favoriteIds.contains(item.id),
          onFavoriteToggle: () {
            final ids = ref.read(favoriteFurnitureIdsProvider.notifier);
            final current = Set<String>.from(ids.state);
            if (current.contains(item.id)) {
              current.remove(item.id);
            } else {
              current.add(item.id);
            }
            ids.state = current;
          },
          onTap: () => _openModelViewer(context, item),
        );
      },
    );
  }

  void _openModelViewer(BuildContext context, FurnitureItem item) {
    // Convert FurnitureItem to FurnitureModel for the info sheet
    final furnitureModel = FurnitureModel.fromJson({
      'id': item.id,
      'name': item.name,
      'category': item.category,
      'style': item.style,
      'description': item.description ?? '',
      'thumbnail_url': item.thumbnailUrl,
      'model_url': item.modelUrl,
      'tags': item.tags,
    });

    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        reverseTransitionDuration: const Duration(milliseconds: 350),
        pageBuilder: (context, animation, secondaryAnimation) {
          return ModelViewerScreen(
            modelUrl: item.fullModelUrl,
            modelName: item.name,
            furniture: furnitureModel,
            heroTag: 'furniture_${item.id}',
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: child,
          );
        },
      ),
    );
  }

  // ── Empty state ──────────────────────────────────────────
  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 64,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            'No furniture found',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Try adjusting your filters or search',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
        ],
      ),
    );
  }

  // ── Shimmer placeholder grid ──────────────────────────────
  Widget _buildShimmerGrid() {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade300,
      highlightColor: Colors.grey.shade100,
      child: GridView.builder(
        padding: const EdgeInsets.all(12),
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.72,
        ),
        itemCount: 6,
        itemBuilder: (_, _) => Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(height: 14, width: 100, color: Colors.white),
                    const SizedBox(height: 6),
                    Container(height: 10, width: 60, color: Colors.white),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _capitalize(String s) =>
      s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
}

// ── Category/Style filter chip ──────────────────────────────
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        showCheckmark: false,
      ),
    );
  }
}
