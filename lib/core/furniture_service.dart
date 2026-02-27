import 'dart:developer' as dev;
import 'api_service.dart';
import 'constants.dart';
import 'models/furniture_model.dart';

/// Service responsible for fetching furniture items from the GruhaAlankar API.
class FurnitureService {
  FurnitureService({ApiService? apiService})
    : _api = apiService ?? ApiService();

  final ApiService _api;

  /// Fetches the full list of furniture from the backend.
  /// Optionally filters by [category] and/or [style].
  Future<List<FurnitureModel>> fetchFurniture({
    String? category,
    String? style,
  }) async {
    try {
      dev.log('Fetching furniture catalog...', name: 'FurnitureService');

      // Build query parameters for server-side filtering.
      final queryParams = <String, String>{};
      if (category != null && category.isNotEmpty) {
        queryParams['category'] = category;
      }
      if (style != null && style.isNotEmpty) {
        queryParams['style'] = style;
      }

      final response = await _api.get(
        '${AppConstants.apiPrefix}/furniture',
        queryParams: queryParams.isNotEmpty ? queryParams : null,
      );

      // The API response wraps items in a 'data' key.
      final dynamic data = response['data'] ?? response;

      if (data is! List) {
        dev.log(
          'Invalid JSON format: expected a List.',
          name: 'FurnitureService',
        );
        throw ApiException('Invalid data format received from server.');
      }

      final items = <FurnitureModel>[];
      for (final jsonItem in data) {
        if (jsonItem is Map<String, dynamic>) {
          try {
            items.add(FurnitureModel.fromJson(jsonItem));
          } catch (e) {
            dev.log(
              'Failed to parse item: $jsonItem ($e)',
              name: 'FurnitureService',
            );
            // Skip broken items rather than crashing the whole list
          }
        }
      }

      dev.log(
        'Successfully fetched ${items.length} items.',
        name: 'FurnitureService',
      );
      return items;
    } on ApiException catch (e) {
      dev.log('API Exception: ${e.message}', name: 'FurnitureService');
      rethrow;
    } catch (e) {
      dev.log(
        'Unexpected error fetching furniture: $e',
        name: 'FurnitureService',
      );
      throw ApiException('Unexpected error: $e');
    }
  }

  /// Fetches a single furniture item by its ID.
  Future<FurnitureModel?> fetchFurnitureById(String id) async {
    try {
      final response = await _api.get(
        '${AppConstants.apiPrefix}/furniture/$id',
      );
      final data = response['data'];
      if (data is Map<String, dynamic>) {
        return FurnitureModel.fromJson(data);
      }
      return null;
    } on ApiException catch (e) {
      dev.log('API Exception: ${e.message}', name: 'FurnitureService');
      rethrow;
    } catch (e) {
      dev.log('Error fetching furniture $id: $e', name: 'FurnitureService');
      throw ApiException('Unexpected error: $e');
    }
  }
}
