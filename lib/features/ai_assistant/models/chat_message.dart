import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/models/ai_interaction_result.dart';

/// The sender of a chat message.
enum MessageRole { user, assistant, system }

/// Current state of a message (for loading/retry UX).
enum MessageStatus { sending, sent, error }

/// A single message in the AI assistant conversation.
@immutable
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    this.imageFile,
    this.aiResult,
    this.status = MessageStatus.sent,
    this.timestamp,
  });

  /// Unique identifier (use DateTime milliseconds or UUID).
  final String id;

  /// Who sent this message.
  final MessageRole role;

  /// Plain-text content of the message.
  final String text;

  /// Attached image (only for user messages with room photos).
  final File? imageFile;

  /// Structured AI result (only for assistant messages).
  final AIInteractionResult? aiResult;

  /// Delivery status — used for loading indicator and retry.
  final MessageStatus status;

  /// When the message was created.
  final DateTime? timestamp;

  /// Whether this message has furniture recommendations.
  bool get hasFurniture => aiResult?.hasFurniture ?? false;

  /// Whether this message contains room insights.
  bool get hasRoomInsights => aiResult?.isRoomAnalysis ?? false;

  /// Create a copy with updated fields.
  ChatMessage copyWith({
    String? text,
    AIInteractionResult? aiResult,
    MessageStatus? status,
  }) {
    return ChatMessage(
      id: id,
      role: role,
      text: text ?? this.text,
      imageFile: imageFile,
      aiResult: aiResult ?? this.aiResult,
      status: status ?? this.status,
      timestamp: timestamp,
    );
  }
}
