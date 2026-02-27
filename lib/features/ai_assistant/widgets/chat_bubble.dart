import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/models/ai_interaction_result.dart';
import '../models/chat_message.dart';
import 'furniture_recommendation_card.dart';
import 'room_insights_card.dart';

/// A single chat bubble in the WhatsApp-style conversation.
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.message,
    this.onRetry,
    this.onViewInAr,
    this.onVisualizeAll,
  });

  final ChatMessage message;
  final VoidCallback? onRetry;
  final void Function(RecommendedFurniture)? onViewInAr;

  /// Called when the user taps "Visualize in AR" — passes all
  /// recommended furniture from this message.
  final void Function(List<RecommendedFurniture>)? onVisualizeAll;

  bool get _isUser => message.role == MessageRole.user;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Align(
      alignment: _isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.82,
        ),
        child: _isUser ? _buildUserBubble(context, cs) : _buildAssistantBubble(context, cs),
      ),
    );
  }

  // ── User bubble ───────────────────────────────────────────

  Widget _buildUserBubble(BuildContext context, ColorScheme cs) {
    return Card(
      color: cs.primary,
      elevation: 1,
      margin: const EdgeInsets.only(left: 48, right: 8, top: 4, bottom: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: const Radius.circular(16),
          bottomRight: const Radius.circular(4),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (message.imageFile != null) _buildImagePreview(message.imageFile!),
            if (message.text.isNotEmpty)
              Text(
                message.text,
                style: TextStyle(color: cs.onPrimary, fontSize: 15),
              ),
            const SizedBox(height: 4),
            Text(
              _formatTime(message.timestamp),
              style: TextStyle(
                color: cs.onPrimary.withValues(alpha: 0.7),
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Assistant bubble ──────────────────────────────────────

  Widget _buildAssistantBubble(BuildContext context, ColorScheme cs) {
    final isError = message.status == MessageStatus.error;

    return Card(
      color: isError
          ? cs.errorContainer
          : cs.surfaceContainerHighest,
      elevation: 1,
      margin: const EdgeInsets.only(left: 8, right: 48, top: 4, bottom: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: const Radius.circular(4),
          bottomRight: const Radius.circular(16),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Assistant label
            Row(
              children: [
                Icon(
                  isError ? Icons.error_outline : Icons.auto_awesome,
                  size: 16,
                  color: isError ? cs.error : cs.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  isError ? 'Error' : 'AI Assistant',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isError ? cs.error : cs.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Main text
            if (message.text.isNotEmpty)
              Text(
                message.text,
                style: TextStyle(
                  color: isError ? cs.onErrorContainer : cs.onSurface,
                  fontSize: 15,
                  height: 1.45,
                ),
              ),

            // Room insights section
            if (message.hasRoomInsights) ...[
              const SizedBox(height: 12),
              RoomInsightsCard(insights: message.aiResult!.roomInsights!),
            ],

            // Furniture recommendations
            if (message.hasFurniture) ...[
              const SizedBox(height: 12),
              Text(
                'Recommended Furniture',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              ...message.aiResult!.recommendedFurniture.map(
                (rec) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: FurnitureRecommendationCard(
                    recommendation: rec,
                    onViewInAr: onViewInAr != null
                        ? () => onViewInAr!(rec)
                        : null,
                  ),
                ),
              ),
              // "Visualize in AR" button for all recommendations
              if (onVisualizeAll != null)
                _VisualizeAllButton(
                  count: message.aiResult!.recommendedFurniture.length,
                  onPressed: () => onVisualizeAll!(
                    message.aiResult!.recommendedFurniture,
                  ),
                ),
            ],

            // Layout suggestion (from /api/chat response)
            if (message.aiResult?.hasLayoutSuggestion == true) ...[
              const SizedBox(height: 12),
              _LayoutSuggestionCard(
                zone: message.aiResult!.layoutZone,
                placementHint: message.aiResult!.layoutPlacementHint,
              ),
            ],

            const SizedBox(height: 4),

            // Timestamp + retry
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatTime(message.timestamp),
                  style: TextStyle(
                    color: cs.onSurfaceVariant.withValues(alpha: 0.7),
                    fontSize: 11,
                  ),
                ),
                if (isError && onRetry != null)
                  TextButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Retry'),
                    style: TextButton.styleFrom(
                      foregroundColor: cs.error,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────

  Widget _buildImagePreview(File file) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.file(
          file,
          height: 180,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, e, st) => Container(
            height: 180,
            color: Colors.grey.shade300,
            child: const Icon(Icons.broken_image, size: 40),
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime? time) {
    if (time == null) return '';
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

/// Compact card showing the AI-suggested furniture placement zone and hint.
class _LayoutSuggestionCard extends StatelessWidget {
  const _LayoutSuggestionCard({
    required this.zone,
    required this.placementHint,
  });

  final String zone;
  final String placementHint;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: cs.secondaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.secondary.withValues(alpha: 0.3)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.place_outlined, size: 16, color: cs.secondary),
              const SizedBox(width: 6),
              Text(
                'Layout Suggestion',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: cs.secondary,
                ),
              ),
            ],
          ),
          if (zone.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              zone,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: cs.onSecondaryContainer,
              ),
            ),
          ],
          if (placementHint.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              placementHint,
              style: TextStyle(
                fontSize: 13,
                color: cs.onSecondaryContainer.withValues(alpha: 0.85),
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Prominent button to open all recommended furniture in AR at once.
class _VisualizeAllButton extends StatelessWidget {
  const _VisualizeAllButton({
    required this.count,
    required this.onPressed,
  });

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.view_in_ar, size: 20),
          label: Text(
            count > 1
                ? 'Visualize All $count in AR'
                : 'Visualize in AR',
          ),
          style: FilledButton.styleFrom(
            backgroundColor: cs.primary,
            foregroundColor: cs.onPrimary,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
    );
  }
}
