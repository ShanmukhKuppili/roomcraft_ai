import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/models/ai_interaction_result.dart';
import '../ar/ar_multi_model_screen.dart';
import '../ar/model_viewer_screen.dart';
import 'models/chat_message.dart';
import 'providers/chat_provider.dart';
import 'widgets/chat_bubble.dart';
import 'widgets/typing_indicator.dart';

/// WhatsApp-style AI assistant chat screen.
class AIAssistantScreen extends ConsumerStatefulWidget {
  const AIAssistantScreen({super.key});

  @override
  ConsumerState<AIAssistantScreen> createState() => _AIAssistantScreenState();
}

class _AIAssistantScreenState extends ConsumerState<AIAssistantScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  final _focusNode = FocusNode();
  final _imagePicker = ImagePicker();

  @override
  void dispose() {
    // Clear session context on screen exit (hackathon scope: no persistence)
    ref.read(chatProvider.notifier).clearChat();
    _textController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  // ── Actions ───────────────────────────────────────────────

  void _send() {
    final text = _textController.text.trim();
    if (text.isEmpty && ref.read(chatProvider).pendingImage == null) return;

    ref.read(chatProvider.notifier).send(text);
    _textController.clear();
    _focusNode.requestFocus();
    _scrollToBottom();
  }

  Future<void> _pickImage() async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1920,
      maxHeight: 1920,
      imageQuality: 85,
    );
    if (picked != null) {
      ref.read(chatProvider.notifier).attachImage(File(picked.path));
    }
  }

  Future<void> _takePhoto() async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1920,
      maxHeight: 1920,
      imageQuality: 85,
    );
    if (picked != null) {
      ref.read(chatProvider.notifier).attachImage(File(picked.path));
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _onViewInAr(RecommendedFurniture rec) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ModelViewerScreen(
          modelUrl: rec.furniture.fullModelUrl,
          modelName: rec.furniture.name,
          furniture: rec.furniture,
        ),
      ),
    );
  }

  /// Opens the compatible 3D/AR viewer with all recommended furniture.
  ///
  /// Uses [ArMultiModelScreen] (model_viewer_plus) instead of the old
  /// ar_flutter_plugin-based ArViewScreen which has Sceneform issues.
  void _onVisualizeAllInAr(List<RecommendedFurniture> recommendations) {
    final items = recommendations
        .map((r) => r.furniture)
        .toList();

    if (items.isEmpty) return;

    // Single item → open the regular model viewer directly
    if (items.length == 1) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ModelViewerScreen(
            modelUrl: items.first.fullModelUrl,
            modelName: items.first.name,
            furniture: items.first,
          ),
        ),
      );
      return;
    }

    // Multiple items → multi-model carousel viewer
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ArMultiModelScreen(furnitureItems: items),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(chatProvider);
    final cs = Theme.of(context).colorScheme;

    // Auto-scroll when messages change
    ref.listen(chatProvider, (prev, next) {
      if (prev?.messages.length != next.messages.length || next.isLoading) {
        _scrollToBottom();
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome, size: 22, color: cs.primary),
            const SizedBox(width: 8),
            const Text('AI Assistant'),
          ],
        ),
        actions: [
          if (state.messages.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Clear chat',
              onPressed: () => _showClearDialog(context),
            ),
        ],
      ),
      body: Column(
        children: [
          // ── Message list ───────────────────────────────
          Expanded(
            child: state.messages.isEmpty
                ? _buildEmptyState(cs)
                : _buildMessageList(state, cs),
          ),

          // ── Pending image preview ─────────────────────
          if (state.pendingImage != null)
            _buildPendingImageBar(state.pendingImage!, cs),

          // ── Input bar ─────────────────────────────────
          _buildInputBar(state, cs),
        ],
      ),
    );
  }

  // ── Empty state ───────────────────────────────────────────

  Widget _buildEmptyState(ColorScheme cs) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cs.primaryContainer.withValues(alpha: 0.3),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.auto_awesome,
                size: 48,
                color: cs.primary,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'AI Interior Designer',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Ask about furniture, interior design, or upload\na room photo for personalized recommendations.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: cs.onSurfaceVariant,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _SuggestionChip(
                  label: 'Modern bedroom ideas',
                  onTap: () {
                    _textController.text = 'Suggest modern bedroom furniture';
                    _send();
                  },
                ),
                _SuggestionChip(
                  label: 'Analyze my room',
                  icon: Icons.camera_alt_outlined,
                  onTap: _pickImage,
                ),
                _SuggestionChip(
                  label: 'Living room styles',
                  onTap: () {
                    _textController.text =
                        'What furniture styles work for a living room?';
                    _send();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Message list ──────────────────────────────────────────

  Widget _buildMessageList(ChatState state, ColorScheme cs) {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      itemCount: state.messages.length + (state.isLoading ? 1 : 0),
      itemBuilder: (context, index) {
        // Typing indicator at the end
        if (index == state.messages.length) {
          return const TypingIndicator();
        }

        final message = state.messages[index];
        return ChatBubble(
          message: message,
          onRetry: message.status == MessageStatus.error
              ? () => ref.read(chatProvider.notifier).retry()
              : null,
          onViewInAr: _onViewInAr,
          onVisualizeAll: message.hasFurniture
              ? _onVisualizeAllInAr
              : null,
        );
      },
    );
  }

  // ── Pending image preview bar ─────────────────────────────

  Widget _buildPendingImageBar(File imageFile, ColorScheme cs) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
        border: Border(top: BorderSide(color: cs.outlineVariant, width: 0.5)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              imageFile,
              width: 56,
              height: 56,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Room photo attached',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: cs.onSurface,
                  ),
                ),
                Text(
                  'AI will analyze the room and suggest furniture',
                  style: TextStyle(
                    fontSize: 11,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () =>
                ref.read(chatProvider.notifier).clearPendingImage(),
            icon: Icon(Icons.close, color: cs.onSurfaceVariant, size: 20),
            style: IconButton.styleFrom(
              minimumSize: const Size(32, 32),
              padding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }

  // ── Input bar ─────────────────────────────────────────────

  Widget _buildInputBar(ChatState state, ColorScheme cs) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: cs.surface,
          border: Border(
            top: BorderSide(color: cs.outlineVariant, width: 0.5),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // Image attach button
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'gallery') _pickImage();
                if (value == 'camera') _takePhoto();
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'camera',
                  child: ListTile(
                    leading: Icon(Icons.camera_alt),
                    title: Text('Take Photo'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: 'gallery',
                  child: ListTile(
                    leading: Icon(Icons.photo_library),
                    title: Text('Gallery'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
              icon: Icon(
                Icons.add_photo_alternate_outlined,
                color: cs.primary,
              ),
              tooltip: 'Attach image',
              padding: EdgeInsets.zero,
            ),

            // Text field
            Expanded(
              child: TextField(
                controller: _textController,
                focusNode: _focusNode,
                maxLines: 4,
                minLines: 1,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  hintText: state.pendingImage != null
                      ? 'Add a message about this room...'
                      : 'Ask about furniture or rooms...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  isDense: true,
                ),
                enabled: !state.isLoading,
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(width: 4),

            // Send button
            IconButton.filled(
              onPressed: state.isLoading ? null : _send,
              icon: state.isLoading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: cs.onPrimary,
                      ),
                    )
                  : const Icon(Icons.send),
              style: IconButton.styleFrom(
                backgroundColor: cs.primary,
                disabledBackgroundColor: cs.primary.withValues(alpha: 0.5),
                foregroundColor: cs.onPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Clear dialog ──────────────────────────────────────────

  void _showClearDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Chat'),
        content: const Text(
          'This will clear all messages and room context. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              ref.read(chatProvider.notifier).clearChat();
              Navigator.pop(ctx);
            },
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }
}

// ── Suggestion Chip ─────────────────────────────────────────

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({
    required this.label,
    required this.onTap,
    this.icon,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return ActionChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16),
            const SizedBox(width: 4),
          ],
          Text(label),
        ],
      ),
      onPressed: onTap,
      backgroundColor: cs.primaryContainer.withValues(alpha: 0.3),
      side: BorderSide(color: cs.primary.withValues(alpha: 0.3)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }
}
