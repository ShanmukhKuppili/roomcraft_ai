import 'package:flutter/foundation.dart';

import 'furniture_model.dart';

// ── Context ─────────────────────────────────────────────────

/// Describes the type of AI interaction being performed.
enum AIContext {
  /// Room analysis with an image.
  roomAnalysis,

  /// Text-only chat about furniture / interior design.
  chat,

  /// Query about specific furniture items.
  furnitureQuery,
}

// ── Room Insights ───────────────────────────────────────────

/// Structured insights returned from AI room analysis.
@immutable
class RoomInsights {
  const RoomInsights({
    this.roomType = '',
    this.style = '',
    this.colors = const [],
    this.spaceSize = '',
    this.lighting = '',
    this.colorScheme = '',
    this.existingFurniture = const [],
    this.suggestions = '',
  });

  final String roomType;
  final String style;
  final List<String> colors;
  final String spaceSize;
  final String lighting;
  final String colorScheme;
  final List<String> existingFurniture;
  final String suggestions;

  factory RoomInsights.fromJson(Map<String, dynamic> json) {
    return RoomInsights(
      roomType: json['room_type']?.toString() ?? '',
      style: json['style']?.toString() ?? '',
      colors: _parseStringList(json['colors']),
      spaceSize: json['space_size']?.toString() ?? '',
      lighting: json['lighting']?.toString() ?? '',
      colorScheme: json['color_scheme']?.toString() ?? '',
      existingFurniture: _parseStringList(json['existing_furniture']),
      suggestions: json['suggestions']?.toString() ?? '',
    );
  }

  /// Human-readable summary built from structured fields.
  String toSummary() {
    final parts = <String>[];
    if (roomType.isNotEmpty) parts.add('Room type: $roomType');
    if (style.isNotEmpty) parts.add('Style: $style');
    if (spaceSize.isNotEmpty) parts.add('Size: $spaceSize');
    if (lighting.isNotEmpty) parts.add('Lighting: $lighting');
    if (colorScheme.isNotEmpty) parts.add('Color scheme: $colorScheme');
    if (existingFurniture.isNotEmpty) {
      parts.add('Existing furniture: ${existingFurniture.join(', ')}');
    }
    if (suggestions.isNotEmpty) parts.add('\n$suggestions');
    return parts.join('\n');
  }

  static List<String> _parseStringList(dynamic raw) {
    if (raw is List) {
      return raw
          .map((e) => e?.toString() ?? '')
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return const [];
  }
}

// ── Recommended Furniture ───────────────────────────────────

/// A furniture item with AI-generated recommendation metadata.
@immutable
class RecommendedFurniture {
  const RecommendedFurniture({
    required this.furniture,
    this.recommendationScore = 0,
    this.reasons = const [],
  });

  /// The underlying furniture model.
  final FurnitureModel furniture;

  /// AI confidence score (0–100).
  final int recommendationScore;

  /// Human-readable reasons why this item was recommended.
  final List<String> reasons;

  factory RecommendedFurniture.fromJson(Map<String, dynamic> json) {
    return RecommendedFurniture(
      furniture: FurnitureModel.fromJson(json),
      recommendationScore: (json['recommendation_score'] as num?)?.toInt() ?? 0,
      reasons: RoomInsights._parseStringList(json['reasons']),
    );
  }
}

// ── AI Interaction Result ───────────────────────────────────

/// Unified result from any AI interaction (room analysis or chat).
@immutable
class AIInteractionResult {
  const AIInteractionResult({
    this.assistantMessage = '',
    this.roomInsights,
    this.recommendedFurniture = const [],
    this.rawAnalysis,
    this.confidenceScore,
    this.sessionId,
    this.chatInsightStyle = '',
    this.chatInsightTone = '',
    this.layoutZone = '',
    this.layoutPlacementHint = '',
  });

  /// Natural-language response to show in the UI.
  final String assistantMessage;

  /// Structured room insights (only for room analysis).
  final RoomInsights? roomInsights;

  /// Recommended furniture items with scores and reasons.
  final List<RecommendedFurniture> recommendedFurniture;

  /// Raw analysis map from the backend (for debugging / advanced use).
  final Map<String, dynamic>? rawAnalysis;

  /// Overall confidence score (0.0–1.0), if the backend provides one.
  final double? confidenceScore;

  /// Backend session UUID returned by `/api/chat` (for session continuity).
  final String? sessionId;

  /// Style inferred from chat `insights.suggested_style` (e.g. "modern").
  final String chatInsightStyle;

  /// Tone inferred from chat `insights.tone` (e.g. "professional").
  final String chatInsightTone;

  /// Zone from `layout_suggestion.zone` (e.g. "corner near window").
  final String layoutZone;

  /// Placement hint from `layout_suggestion.placement_hint`.
  final String layoutPlacementHint;

  /// Whether this result came from a room analysis (i.e., has insights).
  bool get isRoomAnalysis => roomInsights != null;

  /// Whether any furniture was recommended.
  bool get hasFurniture => recommendedFurniture.isNotEmpty;

  /// Whether layout suggestion data is available.
  bool get hasLayoutSuggestion =>
      layoutZone.isNotEmpty || layoutPlacementHint.isNotEmpty;

  /// Factory that parses the `/api/analyze-room` response.
  factory AIInteractionResult.fromRoomAnalysis(Map<String, dynamic> json) {
    // Parse analysis block
    final analysisJson = json['analysis'];
    RoomInsights? insights;
    String message = '';

    if (analysisJson is Map<String, dynamic>) {
      insights = RoomInsights.fromJson(analysisJson);
      message = insights.toSummary();
    }

    // Parse recommended furniture list
    final furnitureList = <RecommendedFurniture>[];
    final rawFurniture = json['furniture'];
    if (rawFurniture is List) {
      for (final item in rawFurniture) {
        if (item is Map<String, dynamic>) {
          try {
            furnitureList.add(RecommendedFurniture.fromJson(item));
          } catch (_) {
            // Skip broken items
          }
        }
      }
    }

    return AIInteractionResult(
      assistantMessage: message,
      roomInsights: insights,
      recommendedFurniture: furnitureList,
      rawAnalysis: analysisJson is Map<String, dynamic> ? analysisJson : null,
    );
  }

  /// Factory that parses a `/api/chat` response.
  ///
  /// Handles fields from the API spec:
  /// `reply`, `session_id`, `insights`, `recommended_furniture`,
  /// `confidence`, `layout_suggestion`.
  factory AIInteractionResult.fromChat(Map<String, dynamic> json) {
    // ── Reply text ───────────────────────────────────────
    final reply =
        json['reply']?.toString() ??
        json['response']?.toString() ??
        json['message']?.toString() ??
        'No response from assistant.';

    // ── Insights block ────────────────────────────────────
    String chatInsightStyle = '';
    String chatInsightTone = '';
    final insightsJson = json['insights'];
    if (insightsJson is Map<String, dynamic>) {
      chatInsightStyle =
          insightsJson['suggested_style']?.toString() ?? '';
      chatInsightTone = insightsJson['tone']?.toString() ?? '';
    }

    // ── Layout suggestion ────────────────────────────────
    String layoutZone = '';
    String layoutPlacementHint = '';
    final layoutJson = json['layout_suggestion'];
    if (layoutJson is Map<String, dynamic>) {
      layoutZone = layoutJson['zone']?.toString() ?? '';
      layoutPlacementHint =
          layoutJson['placement_hint']?.toString() ?? '';
    }

    // ── Recommended furniture ────────────────────────────
    final furnitureList = <RecommendedFurniture>[];
    final rawFurniture = json['recommended_furniture'];
    if (rawFurniture is List) {
      for (final item in rawFurniture) {
        if (item is Map<String, dynamic>) {
          try {
            furnitureList.add(RecommendedFurniture.fromJson(item));
          } catch (_) {
            // Skip malformed items silently
          }
        }
      }
    }

    // ── Confidence: API returns 0-100, normalise to 0.0-1.0 ─
    final rawConfidence = json['confidence'];
    double? confidence;
    if (rawConfidence is num) {
      confidence = rawConfidence.toDouble() / 100.0;
    }

    return AIInteractionResult(
      assistantMessage: reply,
      recommendedFurniture: furnitureList,
      confidenceScore: confidence,
      sessionId: json['session_id']?.toString(),
      chatInsightStyle: chatInsightStyle,
      chatInsightTone: chatInsightTone,
      layoutZone: layoutZone,
      layoutPlacementHint: layoutPlacementHint,
    );
  }
}
