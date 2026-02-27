import 'package:flutter/material.dart';

/// Parsed response from POST /analyze-room.
class RoomAnalysisResult {
  const RoomAnalysisResult({required this.explanation, required this.assets});

  final String explanation;
  final List<RecommendedAsset> assets;

  factory RoomAnalysisResult.fromJson(Map<String, dynamic> json) {
    final rawAssets = json['assets'] as List<dynamic>? ?? [];
    return RoomAnalysisResult(
      explanation:
          json['explanation']?.toString() ?? 'No explanation provided.',
      assets: rawAssets
          .map((e) => RecommendedAsset.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// A single recommended furniture asset.
class RecommendedAsset {
  const RecommendedAsset({required this.modelUrl, this.color});

  final String modelUrl;
  final Color? color;

  factory RecommendedAsset.fromJson(Map<String, dynamic> json) {
    return RecommendedAsset(
      modelUrl: json['model_url']?.toString() ?? '',
      color: _parseColor(json['color']?.toString()),
    );
  }

  /// Parse hex color string like "#808080" into a [Color].
  static Color? _parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return null;
    try {
      final cleaned = hex.replaceFirst('#', '');
      if (cleaned.length == 6) {
        return Color(int.parse('FF$cleaned', radix: 16));
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
