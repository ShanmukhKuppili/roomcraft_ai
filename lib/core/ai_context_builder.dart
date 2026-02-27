import 'models/ai_interaction_result.dart';

// ── AISessionState ──────────────────────────────────────────

/// Lightweight in-memory session that accumulates context across
/// multiple AI interactions. **Not persisted** (hackathon scope).
///
/// The [AIContextBuilder] reads from this to include previous insights
/// automatically in every new request.
class AISessionState {
  /// Last room analysis insights (updated after each room analysis).
  RoomInsights? lastRoomInsights;

  /// IDs of all furniture previously suggested in this session.
  final Set<String> suggestedFurnitureIds = {};

  /// Last detected user style preference (e.g. "modern").
  String preferredStyle = '';

  /// Last detected user tone preference (e.g. "professional", "minimal").
  String preferredTone = '';

  /// Backend session UUID returned by `/api/chat` — sent back on next call
  /// so the backend can continue the same conversation thread.
  String backendSessionId = '';

  /// Rolling summary of the last 3 assistant messages.
  final List<String> _recentAssistantMessages = [];

  /// Maximum number of recent messages to keep.
  static const int _maxRecent = 3;

  /// Returns the last ≤ 3 assistant messages joined as a summary.
  String get conversationSummary {
    if (_recentAssistantMessages.isEmpty) return '';
    return _recentAssistantMessages.join('\n---\n');
  }

  /// Update session after receiving an AI result.
  void updateFromResult(AIInteractionResult result) {
    // Backend session ID (from /api/chat responses)
    if (result.sessionId != null && result.sessionId!.isNotEmpty) {
      backendSessionId = result.sessionId!;
    }

    // Room insights
    if (result.roomInsights != null) {
      lastRoomInsights = result.roomInsights;

      // Infer style preference from analysis
      final style = result.roomInsights!.style;
      if (style.isNotEmpty) preferredStyle = style;
    }

    // Style inferred from chat insights (e.g. "modern")
    if (result.chatInsightStyle.isNotEmpty) {
      preferredStyle = result.chatInsightStyle;
    }

    // Tone inferred from chat insights (e.g. "professional")
    if (result.chatInsightTone.isNotEmpty) {
      preferredTone = result.chatInsightTone;
    }

    // Track suggested furniture IDs
    for (final rec in result.recommendedFurniture) {
      suggestedFurnitureIds.add(rec.furniture.id);
    }

    // Rolling conversation summary
    if (result.assistantMessage.isNotEmpty) {
      _recentAssistantMessages.add(result.assistantMessage);
      while (_recentAssistantMessages.length > _maxRecent) {
        _recentAssistantMessages.removeAt(0);
      }
    }
  }

  /// Reset everything — call on screen exit or "Clear Chat".
  void clear() {
    lastRoomInsights = null;
    suggestedFurnitureIds.clear();
    preferredStyle = '';
    preferredTone = '';
    backendSessionId = '';
    _recentAssistantMessages.clear();
  }
}

// ── AIPromptContext ─────────────────────────────────────────

/// Structured context object built by [AIContextBuilder].
/// Passed to the backend alongside the user message so the AI
/// has full awareness of the conversation and room state.
class AIPromptContext {
  const AIPromptContext({
    this.systemPrompt = '',
    this.userPrompt = '',
    this.conversationSummary = '',
    this.detectedRoomType = '',
    this.detectedStyle = '',
    this.dominantColors = const [],
    this.existingFurniture = const [],
    this.previousRecommendations = const [],
    this.sessionId = '',
  });

  /// System-level instruction for the AI.
  final String systemPrompt;

  /// Combined user message with room context.
  final String userPrompt;

  /// Brief summary of the conversation so far.
  final String conversationSummary;

  /// Detected room type from last analysis (e.g., "bedroom").
  final String detectedRoomType;

  /// Detected style from last analysis (e.g., "modern").
  final String detectedStyle;

  /// Dominant colors detected in the room.
  final List<String> dominantColors;

  /// Furniture already present in the room.
  final List<String> existingFurniture;

  /// IDs of previously recommended furniture (to avoid repeats).
  final List<String> previousRecommendations;

  /// Backend session UUID — sent back to continue the same session thread.
  final String sessionId;

  /// Builds the JSON body for `POST /api/chat`.
  ///
  /// Maps to the API spec: `message`, optional `session_id`, and `context`
  /// sub-object with `style_preference` and `conversation_summary`.
  Map<String, dynamic> toChatJson() {
    final contextData = <String, dynamic>{};
    if (detectedStyle.isNotEmpty) {
      contextData['style_preference'] = detectedStyle;
    }
    if (conversationSummary.isNotEmpty) {
      contextData['conversation_summary'] = conversationSummary;
    }

    return {
      'message': userPrompt,
      if (sessionId.isNotEmpty) 'session_id': sessionId,
      if (contextData.isNotEmpty) 'context': contextData,
    };
  }

  /// Legacy alias — kept for backward compatibility.
  Map<String, dynamic> toJson() => toChatJson();
}

// ── AIContextBuilder ────────────────────────────────────────

/// Builds a structured, context-aware [AIPromptContext] for AI calls.
///
/// Usage:
/// ```dart
/// final context = AIContextBuilder()
///   .withRoomInsights(previousInsights)
///   .withChatHistory(messages)
///   .build('Tell me about modern bedroom furniture');
/// ```
class AIContextBuilder {
  RoomInsights? _roomInsights;
  final List<String> _chatHistory = [];
  final List<String> _previousRecommendationIds = [];
  AISessionState? _session;

  static const String _systemPrompt =
      'You are an expert interior designer. '
      'Provide practical, structured recommendations. '
      'Return furniture suggestions only if suitable. '
      'Explain reasoning clearly. '
      'Only suggest items from bedroom or living categories. '
      'Always align suggestions with available furniture styles: '
      'modern, traditional, scandinavian, minimal, industrial.';

  /// Attach room insights from a previous analysis.
  AIContextBuilder withRoomInsights(RoomInsights? insights) {
    _roomInsights = insights;
    return this;
  }

  /// Attach chat history (list of previous assistant messages).
  AIContextBuilder withChatHistory(List<String> history) {
    _chatHistory
      ..clear()
      ..addAll(history);
    return this;
  }

  /// Attach previously recommended furniture IDs to avoid repeats.
  AIContextBuilder withPreviousRecommendations(List<String> ids) {
    _previousRecommendationIds
      ..clear()
      ..addAll(ids);
    return this;
  }

  /// Attach the current [AISessionState] so accumulated context
  /// is automatically included in the prompt.
  AIContextBuilder withSession(AISessionState? session) {
    _session = session;
    return this;
  }

  /// Build the final [AIPromptContext] for the given [userMessage].
  AIPromptContext build(String userMessage) {
    // Merge session state into builder fields if a session is attached
    final effectiveInsights = _roomInsights ?? _session?.lastRoomInsights;
    final effectiveHistory = _chatHistory.isNotEmpty
        ? _chatHistory
        : (_session != null && _session!.conversationSummary.isNotEmpty
            ? [_session!.conversationSummary]
            : <String>[]);
    final effectiveRecommendations = _previousRecommendationIds.isNotEmpty
        ? _previousRecommendationIds
        : (_session?.suggestedFurnitureIds.toList() ?? <String>[]);

    final buffer = StringBuffer();

    // ── User message ────────────────────────────────────
    buffer.writeln(userMessage);

    // ── Room context (if available) ─────────────────────
    if (effectiveInsights != null) {
      final ri = effectiveInsights;
      buffer.writeln();
      buffer.writeln('Room Context:');
      if (ri.roomType.isNotEmpty) {
        buffer.writeln('- Room type: ${ri.roomType}');
      }
      if (ri.style.isNotEmpty) {
        buffer.writeln('- Style: ${ri.style}');
      }
      if (ri.colors.isNotEmpty) {
        buffer.writeln('- Colors: ${ri.colors.join(', ')}');
      }
      if (ri.spaceSize.isNotEmpty) {
        buffer.writeln('- Space size: ${ri.spaceSize}');
      }
      if (ri.lighting.isNotEmpty) {
        buffer.writeln('- Lighting: ${ri.lighting}');
      }
      if (ri.existingFurniture.isNotEmpty) {
        buffer.writeln(
          '- Existing furniture: ${ri.existingFurniture.join(', ')}',
        );
      }
    }

    // ── User preferences from session ───────────────────
    if (_session != null) {
      if (_session!.preferredStyle.isNotEmpty) {
        buffer.writeln('\nUser prefers: ${_session!.preferredStyle} style.');
      }
      if (_session!.preferredTone.isNotEmpty) {
        buffer.writeln('User tone preference: ${_session!.preferredTone}.');
      }
    }

    // ── Conversation summary ────────────────────────────
    String conversationSummary = '';
    if (effectiveHistory.isNotEmpty) {
      final recent = effectiveHistory.length > 3
          ? effectiveHistory.sublist(effectiveHistory.length - 3)
          : effectiveHistory;
      conversationSummary = recent.join('\n---\n');
    }

    return AIPromptContext(
      systemPrompt: _systemPrompt,
      userPrompt: buffer.toString().trim(),
      conversationSummary: conversationSummary,
      detectedRoomType: effectiveInsights?.roomType ?? '',
      detectedStyle:
          effectiveInsights?.style.isNotEmpty == true
              ? effectiveInsights!.style
              : (_session?.preferredStyle ?? ''),
      dominantColors: effectiveInsights?.colors ?? const [],
      existingFurniture: effectiveInsights?.existingFurniture ?? const [],
      previousRecommendations: List.unmodifiable(effectiveRecommendations),
      sessionId: _session?.backendSessionId ?? '',
    );
  }
}
