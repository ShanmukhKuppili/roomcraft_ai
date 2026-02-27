import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/models/ai_interaction_result.dart';
import '../../core/widgets/loading_widget.dart';
import '../../core/widgets/error_widget.dart';
import '../ar/ar_view_screen.dart';
import 'providers/room_analysis_provider.dart';

/// AI Room Analysis: pick images → upload → view results → open in AR.
class RoomAnalysisScreen extends ConsumerWidget {
  const RoomAnalysisScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analysis = ref.watch(roomAnalysisProvider);
    final notifier = ref.read(roomAnalysisProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Room Analysis'),
        actions: [
          if (analysis.hasImages || analysis.hasResult)
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Reset',
              onPressed: notifier.reset,
            ),
        ],
      ),
      body: analysis.isAnalyzing
          ? const LoadingWidget(message: 'Analyzing your room…')
          : analysis.hasResult
          ? _ResultView(result: analysis.result!)
          : _PickerView(
              images: analysis.selectedImages,
              errorMessage: analysis.errorMessage,
              onPick: notifier.pickImages,
              onRemove: notifier.removeImage,
              onAnalyze: notifier.analyzeRoom,
            ),
      // FAB: pick or analyze
      floatingActionButton: analysis.isAnalyzing || analysis.hasResult
          ? null
          : FloatingActionButton.extended(
              onPressed: analysis.hasImages
                  ? notifier.analyzeRoom
                  : notifier.pickImages,
              icon: Icon(
                analysis.hasImages
                    ? Icons.auto_fix_high
                    : Icons.add_photo_alternate,
              ),
              label: Text(analysis.hasImages ? 'Analyze' : 'Add Photos'),
            ),
    );
  }
}

// ── Image picker & preview ──────────────────────────────────
class _PickerView extends StatelessWidget {
  const _PickerView({
    required this.images,
    required this.errorMessage,
    required this.onPick,
    required this.onRemove,
    required this.onAnalyze,
  });

  final List<File> images;
  final String? errorMessage;
  final VoidCallback onPick;
  final void Function(int) onRemove;
  final VoidCallback onAnalyze;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (images.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.add_photo_alternate_outlined,
              size: 72,
              color: colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'Add room photos to get\nAI furniture recommendations',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (errorMessage != null) ...[
              const SizedBox(height: 16),
              ErrorWidgetReusable(message: errorMessage!, onRetry: onPick),
            ],
          ],
        ),
      );
    }

    return Column(
      children: [
        if (errorMessage != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: ErrorWidgetReusable(
              message: errorMessage!,
              onRetry: onAnalyze,
            ),
          ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: images.length + 1, // +1 for add button
            itemBuilder: (context, index) {
              if (index == images.length) {
                return GestureDetector(
                  onTap: onPick,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: colorScheme.outline),
                      borderRadius: BorderRadius.circular(
                        AppConstants.defaultRadius,
                      ),
                    ),
                    child: Icon(
                      Icons.add_rounded,
                      size: 36,
                      color: colorScheme.outline,
                    ),
                  ),
                );
              }
              return _ImageTile(
                file: images[index],
                onRemove: () => onRemove(index),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ImageTile extends StatelessWidget {
  const _ImageTile({required this.file, required this.onRemove});

  final File file;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppConstants.defaultRadius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.file(file, fit: BoxFit.cover),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, size: 16, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Analysis result view ────────────────────────────────────
class _ResultView extends StatelessWidget {
  const _ResultView({required this.result});

  final AIInteractionResult result;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final insights = result.roomInsights;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // ── Room Insights chips ─────────────────────────────
        if (insights != null) ...[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (insights.roomType.isNotEmpty)
                _InsightChip(
                  icon: Icons.home_outlined,
                  label: insights.roomType,
                ),
              if (insights.style.isNotEmpty)
                _InsightChip(icon: Icons.style_outlined, label: insights.style),
              if (insights.spaceSize.isNotEmpty)
                _InsightChip(
                  icon: Icons.square_foot,
                  label: insights.spaceSize,
                ),
              if (insights.lighting.isNotEmpty)
                _InsightChip(
                  icon: Icons.light_mode_outlined,
                  label: insights.lighting,
                ),
              if (insights.colorScheme.isNotEmpty)
                _InsightChip(
                  icon: Icons.palette_outlined,
                  label: insights.colorScheme,
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],

        // ── AI Analysis text ────────────────────────────────
        if (result.assistantMessage.isNotEmpty)
          Card(
            child: ExpansionTile(
              leading: Icon(
                Icons.lightbulb_outline,
                color: colorScheme.primary,
              ),
              title: const Text(
                'AI Analysis',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              initiallyExpanded: true,
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Text(
                  result.assistantMessage,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),

        const SizedBox(height: 16),

        // ── Recommended items ───────────────────────────────
        if (result.hasFurniture) ...[
          Text(
            'Recommended Furniture',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ...result.recommendedFurniture.map((rec) {
            final f = rec.furniture;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // Thumbnail or icon
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: f.fullThumbnailUrl.isNotEmpty
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.network(
                                    f.fullThumbnailUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, e, s) => Icon(
                                      Icons.chair,
                                      color: colorScheme.onPrimaryContainer,
                                    ),
                                  ),
                                )
                              : Icon(
                                  Icons.chair,
                                  color: colorScheme.onPrimaryContainer,
                                ),
                        ),
                        const SizedBox(width: 12),
                        // Name + category
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                f.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${f.category} • ${f.style}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Score badge
                        if (rec.recommendationScore > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _scoreColor(rec.recommendationScore),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${rec.recommendationScore}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    // Reasons
                    if (rec.reasons.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ...rec.reasons.map(
                        (r) => Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.check_circle_outline,
                                size: 14,
                                color: colorScheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  r,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),

          const SizedBox(height: 20),

          // ── View All in AR button ─────────────────────────
          FilledButton.icon(
            onPressed: () {
              final urls = result.recommendedFurniture
                  .map((r) => r.furniture.fullModelUrl)
                  .toList();
              if (urls.isNotEmpty) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ArViewScreen(modelUrls: urls),
                  ),
                );
              }
            },
            icon: const Icon(Icons.view_in_ar),
            label: const Text('View All in AR'),
          ),
        ] else
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('No furniture recommendations found.'),
            ),
          ),
      ],
    );
  }

  Color _scoreColor(int score) {
    if (score >= 80) return Colors.green;
    if (score >= 60) return Colors.orange;
    return Colors.red;
  }
}

class _InsightChip extends StatelessWidget {
  const _InsightChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 16),
      label: Text(label, style: const TextStyle(fontSize: 12)),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
    );
  }
}
