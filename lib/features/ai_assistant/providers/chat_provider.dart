import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ai_context_builder.dart';
import '../../../core/ai_service.dart';
import '../../../core/api_service.dart';
import '../../../core/models/ai_interaction_result.dart';
import '../models/chat_message.dart';

// ── State ───────────────────────────────────────────────────

/// Immutable state for the AI assistant chat.
@immutable
class ChatState {
  const ChatState({
    this.messages = const [],
    this.isLoading = false,
    this.pendingImage,
    this.roomInsights,
  });

  /// All messages in the conversation (oldest first).
  final List<ChatMessage> messages;

  /// True while waiting for AI response.
  final bool isLoading;

  /// Image staged by the user before sending.
  final File? pendingImage;

  /// Last room insights from AI analysis — kept for context.
  final RoomInsights? roomInsights;

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? isLoading,
    File? pendingImage,
    bool clearPendingImage = false,
    RoomInsights? roomInsights,
    bool clearRoomInsights = false,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
      pendingImage: clearPendingImage ? null : (pendingImage ?? this.pendingImage),
      roomInsights: clearRoomInsights ? null : (roomInsights ?? this.roomInsights),
    );
  }
}

// ── Notifier ────────────────────────────────────────────────

/// Manages chat messages, AI interactions, and conversation context.
class ChatNotifier extends StateNotifier<ChatState> {
  ChatNotifier({AIService? aiService})
      : _aiService = aiService ?? AIService(),
        _session = AISessionState(),
        super(const ChatState());

  final AIService _aiService;
  final AISessionState _session;

  /// Attach an image to the next message.
  void attachImage(File image) {
    state = state.copyWith(pendingImage: image);
  }

  /// Remove the staged image.
  void clearPendingImage() {
    state = state.copyWith(clearPendingImage: true);
  }

  /// Send a user message (optionally with an attached image).
  ///
  /// 1. Adds user bubble immediately.
  /// 2. Builds context via [AIContextBuilder].
  /// 3. Calls [AIService.interactWithAI].
  /// 4. Adds assistant response bubble (or error bubble with retry).
  Future<void> send(String text) async {
    if (text.trim().isEmpty && state.pendingImage == null) return;

    final userMsg = text.trim();
    final image = state.pendingImage;
    final now = DateTime.now();

    // ── 1. User bubble ──────────────────────────────────
    final userMessage = ChatMessage(
      id: '${now.millisecondsSinceEpoch}_user',
      role: MessageRole.user,
      text: userMsg,
      imageFile: image,
      timestamp: now,
    );

    state = state.copyWith(
      messages: [...state.messages, userMessage],
      isLoading: true,
      clearPendingImage: true,
    );

    // ── 2. Build context ────────────────────────────────
    final previousAssistantMessages = state.messages
        .where((m) => m.role == MessageRole.assistant && m.text.isNotEmpty)
        .map((m) => m.text)
        .toList();

    final previousRecommendationIds = state.messages
        .where((m) => m.aiResult != null)
        .expand(
            (m) => m.aiResult!.recommendedFurniture.map((r) => r.furniture.id))
        .toSet()
        .toList();

    final promptContext = AIContextBuilder()
        .withRoomInsights(state.roomInsights)
        .withChatHistory(previousAssistantMessages)
        .withPreviousRecommendations(previousRecommendationIds)
        .withSession(_session)
        .build(userMsg.isEmpty ? 'Analyze this room image' : userMsg);

    // ── 3. Call AI ──────────────────────────────────────
    final aiContext =
        image != null ? AIContext.roomAnalysis : AIContext.chat;

    try {
      final result = await _aiService.interactWithAI(
        userMessage: userMsg,
        imageFile: image,
        context: aiContext,
        promptContext: promptContext,
      );

      // Preserve room insights for future context
      final updatedInsights = result.roomInsights ?? state.roomInsights;

      // Update in-memory session with latest result
      _session.updateFromResult(result);

      final assistantMessage = ChatMessage(
        id: '${DateTime.now().millisecondsSinceEpoch}_assistant',
        role: MessageRole.assistant,
        text: result.assistantMessage,
        aiResult: result,
        timestamp: DateTime.now(),
      );

      state = state.copyWith(
        messages: [...state.messages, assistantMessage],
        isLoading: false,
        roomInsights: updatedInsights,
      );
    } on ApiException catch (e) {
      _addErrorMessage('Failed: ${e.message}', userMsg, image);
    } catch (e) {
      _addErrorMessage('Something went wrong. Please try again.', userMsg, image);
    }
  }

  /// Retry the last failed message.
  void retry() {
    if (state.messages.isEmpty) return;

    // Find last error assistant message and the user message before it
    final lastMsg = state.messages.last;
    if (lastMsg.role != MessageRole.assistant ||
        lastMsg.status != MessageStatus.error) {
      return;
    }

    // Find the user message that triggered the error
    ChatMessage? userMsg;
    for (int i = state.messages.length - 2; i >= 0; i--) {
      if (state.messages[i].role == MessageRole.user) {
        userMsg = state.messages[i];
        break;
      }
    }
    if (userMsg == null) return;

    // Remove the error message and re-send
    state = state.copyWith(
      messages: state.messages.sublist(0, state.messages.length - 1),
    );

    // Re-attach image if user had one
    if (userMsg.imageFile != null) {
      state = state.copyWith(pendingImage: userMsg.imageFile);
    }

    // Remove the user message too — send() will re-add it
    state = state.copyWith(
      messages: state.messages.sublist(0, state.messages.length - 1),
    );

    send(userMsg.text);
  }

  /// Clear the entire conversation and context.
  void clearChat() {
    _session.clear();
    state = const ChatState();
  }

  /// Add an error message bubble.
  void _addErrorMessage(String errorText, String originalText, File? image) {
    final errorMessage = ChatMessage(
      id: '${DateTime.now().millisecondsSinceEpoch}_error',
      role: MessageRole.assistant,
      text: errorText,
      status: MessageStatus.error,
      timestamp: DateTime.now(),
    );

    state = state.copyWith(
      messages: [...state.messages, errorMessage],
      isLoading: false,
    );
  }

  @override
  void dispose() {
    _aiService.dispose();
    super.dispose();
  }
}

// ── Provider ────────────────────────────────────────────────

final chatProvider = StateNotifierProvider<ChatNotifier, ChatState>((ref) {
  return ChatNotifier();
});
