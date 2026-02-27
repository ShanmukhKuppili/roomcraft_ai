import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api_service.dart';
import '../../../core/constants.dart';
import '../models/furniture_item.dart';

// ── API Instance ────────────────────────────────────────────
final _apiService = ApiService();

// ── Fetch all furniture from API ────────────────────────────
final furnitureProvider = FutureProvider.autoDispose<List<FurnitureItem>>((
  ref,
) async {
  final response = await _apiService.get('${AppConstants.apiPrefix}/furniture');
  final items = response['data'] as List<dynamic>? ?? [];
  return items
      .map((e) => FurnitureItem.fromJson(e as Map<String, dynamic>))
      .toList();
});

// ── Search query state ──────────────────────────────────────
final furnitureSearchProvider = StateProvider.autoDispose<String>((ref) => '');

// ── Category filter state ───────────────────────────────────
final furnitureCategoryProvider = StateProvider.autoDispose<String?>(
  (ref) => null, // null = all categories
);

// ── Style filter state ──────────────────────────────────────
final furnitureStyleProvider = StateProvider.autoDispose<String?>(
  (ref) => null, // null = all styles
);

// ── Favorites state (local, non-persistent) ─────────────────
final favoriteFurnitureIdsProvider = StateProvider<Set<String>>((ref) => {});

// ── Derived: filtered list ──────────────────────────────────
final filteredFurnitureProvider =
    Provider.autoDispose<AsyncValue<List<FurnitureItem>>>((ref) {
      final asyncItems = ref.watch(furnitureProvider);
      final search = ref.watch(furnitureSearchProvider).toLowerCase();
      final category = ref.watch(furnitureCategoryProvider);
      final style = ref.watch(furnitureStyleProvider);

      return asyncItems.whenData((items) {
        var filtered = items;

        // Category filter
        if (category != null && category.isNotEmpty) {
          filtered = filtered.where((i) => i.category == category).toList();
        }

        // Style filter
        if (style != null && style.isNotEmpty) {
          filtered = filtered.where((i) => i.style == style).toList();
        }

        // Search filter
        if (search.isNotEmpty) {
          filtered = filtered
              .where(
                (i) =>
                    i.name.toLowerCase().contains(search) ||
                    i.category.toLowerCase().contains(search) ||
                    i.style.toLowerCase().contains(search) ||
                    i.tags.any((t) => t.toLowerCase().contains(search)),
              )
              .toList();
        }

        return filtered;
      });
    });

// ── Derived: unique categories ──────────────────────────────
final furnitureCategoriesProvider = Provider.autoDispose<List<String>>((ref) {
  final asyncItems = ref.watch(furnitureProvider);
  return asyncItems.whenOrNull(
        data: (items) {
          final cats = items.map((i) => i.category).toSet().toList()..sort();
          return cats;
        },
      ) ??
      [];
});

// ── Derived: unique styles ──────────────────────────────────
final furnitureStylesProvider = Provider.autoDispose<List<String>>((ref) {
  final asyncItems = ref.watch(furnitureProvider);
  return asyncItems.whenOrNull(
        data: (items) {
          final styles =
              items
                  .map((i) => i.style)
                  .where((s) => s.isNotEmpty)
                  .toSet()
                  .toList()
                ..sort();
          return styles;
        },
      ) ??
      [];
});
