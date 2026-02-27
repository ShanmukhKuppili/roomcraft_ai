import 'dart:developer' as dev;
import 'dart:io';

import 'ai_context_builder.dart';
import 'api_service.dart';
import 'constants.dart';
import 'models/ai_interaction_result.dart';

/// Unified AI service that handles room analysis and chat interactions.
///
/// All AI calls MUST go through this service. This ensures:
/// - Consistent timeout handling (60 s)
/// - Safe JSON parsing
/// - Structured results (never raw JSON in UI)
/// - Context-aware prompts via [AIContextBuilder]
class AIService {
  AIService({ApiService? apiService}) : _api = apiService ?? ApiService();

  final ApiService _api;

  /// Single entry-point for all AI interactions.
  ///
  /// If [imageFile] is provided, calls `POST /api/analyze-room` (multipart).
  /// Otherwise calls `POST /api/chat` (text-only).
  ///
  /// Pass [promptContext] (built via [AIContextBuilder]) to include
  /// room insights, chat history, and system prompts.
  ///
  /// Returns a structured [AIInteractionResult] — never raw JSON.
  Future<AIInteractionResult> interactWithAI({
    required String userMessage,
    File? imageFile,
    required AIContext context,
    AIPromptContext? promptContext,
  }) async {
    try {
      if (imageFile != null) {
        return await _analyzeRoom(imageFile, userMessage, promptContext);
      } else {
        return await _chat(userMessage, context, promptContext);
      }
    } on ApiException catch (e) {
      dev.log('AI API error: ${e.message}', name: 'AIService');
      rethrow;
    } catch (e) {
      dev.log('AI unexpected error: $e', name: 'AIService');
      throw ApiException('AI interaction failed: $e');
    }
  }

  /// Calls `POST /api/analyze-room` with the image file.
  Future<AIInteractionResult> _analyzeRoom(
    File imageFile,
    String userMessage,
    AIPromptContext? promptContext,
  ) async {
    dev.log('Analyzing room image: ${imageFile.path}', name: 'AIService');

    // Build multipart fields from context
    final fields = <String, String>{};
    if (promptContext != null) {
      fields['message'] = promptContext.userPrompt;
      fields['system_prompt'] = promptContext.systemPrompt;
      if (promptContext.conversationSummary.isNotEmpty) {
        fields['conversation_summary'] = promptContext.conversationSummary;
      }
    } else if (userMessage.isNotEmpty) {
      fields['message'] = userMessage;
    }

    final response = await _api.postMultipart(
      '${AppConstants.apiPrefix}/analyze-room',
      filePath: imageFile.path,
      fileField: 'image',
      fields: fields.isNotEmpty ? fields : null,
      timeout: AppConstants.aiTimeout,
    );

    if (response['success'] == false) {
      final error = response['error']?.toString() ?? 'Unknown error';
      throw ApiException('Room analysis failed: $error');
    }

    // Resolve relative URLs in the furniture array before parsing.
    _resolveRelativeUrls(response);

    return AIInteractionResult.fromRoomAnalysis(response);
  }

  /// Ensures every `model_url` and `thumbnail_url` in the response
  /// furniture list is an absolute URL (prepends [AppConstants.baseUrl]
  /// for paths starting with `/`).
  ///
  /// [key] is the JSON array field name: `'furniture'` for room analysis,
  /// `'recommended_furniture'` for chat responses.
  void _resolveRelativeUrls(
    Map<String, dynamic> response, {
    String key = 'furniture',
  }) {
    final furniture = response[key];
    if (furniture is! List) return;

    for (final item in furniture) {
      if (item is Map<String, dynamic>) {
        item['model_url'] = _toAbsoluteUrl(item['model_url']);
        item['thumbnail_url'] = _toAbsoluteUrl(item['thumbnail_url']);
      }
    }
  }

  /// Converts a relative path (e.g. `/static/models/bed.glb`) to a full URL.
  /// Returns the original value if it's already absolute or empty/null.
  String? _toAbsoluteUrl(dynamic url) {
    if (url == null) return null;
    final s = url.toString();
    if (s.isEmpty) return s;
    if (s.startsWith('http://') || s.startsWith('https://')) return s;
    return '${AppConstants.baseUrl}$s';
  }

  /// Calls `POST /api/chat` for text-only AI interaction.
  ///
  /// Builds the request body matching the `/api/chat` spec:
  /// `message`, optional `session_id`, and a `context` sub-object
  /// with `style_preference` and `conversation_summary`.
  Future<AIInteractionResult> _chat(
    String userMessage,
    AIContext context,
    AIPromptContext? promptContext,
  ) async {
    dev.log(
      'Sending chat message (context: ${context.name}): $userMessage',
      name: 'AIService',
    );

    // Build request body aligned with /api/chat spec
    final Map<String, dynamic> body;
    if (promptContext != null) {
      body = promptContext.toChatJson();
    } else {
      body = {'message': userMessage};
    }

    try {
      final response = await _api.post(
        '${AppConstants.apiPrefix}/chat',
        body: body,
        timeout: AppConstants.aiTimeout,
      );

      if (response['success'] == false) {
        final error = response['error']?.toString() ?? 'Unknown error';
        throw ApiException('Chat failed: $error');
      }

      // Resolve relative model/thumbnail URLs in recommended_furniture
      _resolveRelativeUrls(response, key: 'recommended_furniture');

      return AIInteractionResult.fromChat(response);
    } on ApiException catch (e) {
      // If /api/chat endpoint doesn't exist (404), return graceful fallback.
      if (e.statusCode == 404) {
        dev.log(
          'Chat endpoint not available, returning fallback.',
          name: 'AIService',
        );
        return const AIInteractionResult(
          assistantMessage:
              'Chat is not available yet. '
              'Try analyzing a room by uploading an image instead!',
        );
      }
      rethrow;
    }
  }

  /// Quick check if the analysis service is available.
  Future<bool> isAnalysisReady() async {
    try {
      final response = await _api.get(
        '${AppConstants.apiPrefix}/analyze-room/test',
      );
      return response['status'] == 'ready';
    } catch (_) {
      return false;
    }
  }

  /// Dispose the underlying HTTP client.
  void dispose() {
    _api.dispose();
  }
}
