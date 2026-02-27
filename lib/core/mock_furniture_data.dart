import 'models/furniture_model.dart';

/// Provides static mock data for the furniture catalog.
/// Mirrors the GruhaAlankar API response format.
class MockFurnitureData {
  MockFurnitureData._();

  /// Mock furniture catalog items matching the API format.
  static final List<FurnitureModel> items = [
    FurnitureModel.fromJson(const {
      'id': 'sofa_001',
      'name': 'Modern Single Seater Sofa',
      'category': 'living',
      'style': 'modern',
      'thumbnail_url': '',
      'model_url': '/static/models/living/sofa/singleSeater/sofa1.glb',
      'description': 'Compact modern sofa perfect for small living spaces.',
      'available_colors': ['#808080', '#2C2C2C', '#FFFFFF'],
      'dimensions': {'width': 1.0, 'depth': 0.9, 'height': 0.8},
      'tags': ['sofa', 'seating', 'modern', 'single-seater'],
    }),
    FurnitureModel.fromJson(const {
      'id': 'bed_001',
      'name': 'Classic Wooden Bed',
      'category': 'bedroom',
      'style': 'traditional',
      'thumbnail_url': '',
      'model_url': '/static/models/bedroom/bed1.glb',
      'description': 'Elegant wooden bed with a classic design.',
      'available_colors': ['#8B4513', '#D2691E', '#F5DEB3'],
      'dimensions': {'width': 2.0, 'depth': 1.8, 'height': 1.2},
      'tags': ['bed', 'bedroom', 'wooden', 'traditional'],
    }),
    FurnitureModel.fromJson(const {
      'id': 'chair_001',
      'name': 'Modern Accent Chair',
      'category': 'living',
      'style': 'modern',
      'thumbnail_url': '',
      'model_url': '/static/models/living/singlechair/chair1.glb',
      'description': 'Stylish accent chair for contemporary living rooms.',
      'available_colors': ['#4A90D9', '#2C2C2C', '#FFFFFF'],
      'dimensions': {'width': 0.7, 'depth': 0.75, 'height': 0.85},
      'tags': ['chair', 'seating', 'modern', 'accent'],
    }),
    FurnitureModel.fromJson(const {
      'id': 'sofa_002',
      'name': 'Three Seater Sofa',
      'category': 'living',
      'style': 'modern',
      'thumbnail_url': '',
      'model_url': '/static/models/living/sofa/threeSeater/sofa2.glb',
      'description': 'Spacious three-seater sofa for family rooms.',
      'available_colors': ['#556B2F', '#8B4513', '#2F4F4F'],
      'dimensions': {'width': 2.2, 'depth': 0.95, 'height': 0.85},
      'tags': ['sofa', 'seating', 'modern', 'three-seater'],
    }),
  ];

  static Future<List<FurnitureModel>> fetchFurniture() async {
    // Simulate network delay
    await Future.delayed(const Duration(milliseconds: 800));
    return items;
  }

  static Future<List<FurnitureModel>> fetchFurnitureByCategory(
    String category,
  ) async {
    await Future.delayed(const Duration(milliseconds: 800));
    return items.where((i) => i.category == category).toList();
  }

  static Future<List<String>> fetchCategories() async {
    await Future.delayed(const Duration(milliseconds: 400));
    return items.map((i) => i.category).toSet().toList();
  }
}
