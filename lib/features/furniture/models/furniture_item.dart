import '../../../core/constants.dart';

/// Data model for a furniture item from the catalog API.
class FurnitureItem {
  const FurnitureItem({
    required this.id,
    required this.name,
    required this.category,
    required this.thumbnailUrl,
    required this.modelUrl,
    this.style = '',
    this.description,
    this.tags = const [],
  });

  final String id;
  final String name;
  final String category;
  final String style;
  final String thumbnailUrl;
  final String modelUrl;
  final String? description;
  final List<String> tags;

  /// Returns the absolute URL for the GLB model.
  /// Prepends [AppConstants.baseUrl] if [modelUrl] is relative.
  String get fullModelUrl {
    if (modelUrl.startsWith('http://') || modelUrl.startsWith('https://')) {
      return modelUrl;
    }
    return '${AppConstants.baseUrl}$modelUrl';
  }

  /// Returns the absolute thumbnail URL.
  String get fullThumbnailUrl {
    if (thumbnailUrl.isEmpty) return '';
    if (thumbnailUrl.startsWith('http://') ||
        thumbnailUrl.startsWith('https://')) {
      return thumbnailUrl;
    }
    return '${AppConstants.baseUrl}$thumbnailUrl';
  }

  factory FurnitureItem.fromJson(Map<String, dynamic> json) {
    return FurnitureItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Unnamed',
      category: json['category']?.toString() ?? 'Other',
      style: json['style']?.toString() ?? '',
      thumbnailUrl: json['thumbnail_url']?.toString() ?? '',
      modelUrl: json['model_url']?.toString() ?? '',
      description: json['description']?.toString(),
      tags: _parseTags(json['tags']),
    );
  }

  static List<String> _parseTags(dynamic raw) {
    if (raw == null) return const [];
    if (raw is List) {
      return raw
          .map((t) => t?.toString() ?? '')
          .where((t) => t.isNotEmpty)
          .toList();
    }
    return const [];
  }
}
