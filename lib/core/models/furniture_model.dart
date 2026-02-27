import 'dart:convert';
import 'package:flutter/material.dart';

import '../constants.dart';

/// Data model representing a furniture item from the GruhaAlankar API.
@immutable
class FurnitureModel {
  const FurnitureModel({
    required this.id,
    required this.name,
    required this.category,
    required this.thumbnailUrl,
    required this.modelUrl,
    this.style = '',
    this.description = '',
    this.dimensions,
    this.tags = const [],
    this.availableColors = const [],
  });

  final String id;
  final String name;
  final String category;
  final String style;
  final String description;
  final String thumbnailUrl;

  /// Model URL from the API — may be relative (e.g., `/static/models/...`).
  final String modelUrl;

  /// Dimensions of the furniture (width, depth, height in meters).
  final Map<String, double>? dimensions;

  /// Searchable tags.
  final List<String> tags;

  /// Hex color strings parsed into [Color] objects.
  final List<Color> availableColors;

  /// Returns the absolute URL for loading the GLB model.
  /// If [modelUrl] is relative (starts with `/`), prepends [AppConstants.baseUrl].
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

  factory FurnitureModel.fromJson(Map<String, dynamic> json) {
    return FurnitureModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Unnamed',
      category: json['category']?.toString() ?? 'Other',
      style: json['style']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      thumbnailUrl: json['thumbnail_url']?.toString() ?? '',
      modelUrl: json['model_url']?.toString() ?? '',
      dimensions: _parseDimensions(json['dimensions']),
      tags: _parseTags(json['tags']),
      availableColors: _parseColors(json['available_colors']),
    );
  }

  // ── Dimension parsing ─────────────────────────────────────
  static Map<String, double>? _parseDimensions(dynamic raw) {
    if (raw == null || raw is! Map) return null;
    try {
      return {
        'width': (raw['width'] as num?)?.toDouble() ?? 0,
        'depth': (raw['depth'] as num?)?.toDouble() ?? 0,
        'height': (raw['height'] as num?)?.toDouble() ?? 0,
      };
    } catch (_) {
      return null;
    }
  }

  // ── Tags parsing ──────────────────────────────────────────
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

  // ── Color parsing ─────────────────────────────────────────
  static List<Color> _parseColors(dynamic raw) {
    if (raw == null) return const [];
    try {
      List<dynamic> colorList;
      if (raw is String) {
        final decoded = jsonDecode(raw);
        if (decoded is! List) return const [];
        colorList = decoded;
      } else if (raw is List) {
        colorList = raw;
      } else {
        return const [];
      }
      return colorList
          .map((c) => _hexToColor(c?.toString()))
          .whereType<Color>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Color? _hexToColor(String? hex) {
    if (hex == null || hex.isEmpty) return null;
    final cleaned = hex.replaceFirst('#', '');
    if (cleaned.length != 6) return null;
    final value = int.tryParse('FF$cleaned', radix: 16);
    return value != null ? Color(value) : null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FurnitureModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'FurnitureModel($name, $category, $style)';
}
