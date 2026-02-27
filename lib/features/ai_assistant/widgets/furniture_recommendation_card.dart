import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/models/ai_interaction_result.dart';

/// Compact card showing a recommended furniture item with score and reasons.
class FurnitureRecommendationCard extends StatelessWidget {
  const FurnitureRecommendationCard({
    super.key,
    required this.recommendation,
    this.onViewInAr,
  });

  final RecommendedFurniture recommendation;
  final VoidCallback? onViewInAr;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final f = recommendation.furniture;
    final score = recommendation.recommendationScore;

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          // ── Thumbnail ──────────────────────────────────
          ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(12),
              bottomLeft: Radius.circular(12),
            ),
            child: SizedBox(
              width: 80,
              height: 90,
              child: f.fullThumbnailUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: f.fullThumbnailUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, url) => Container(
                        color: cs.surfaceContainerHighest,
                        child: const Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      ),
                      errorWidget: (_, url, e) => Container(
                        color: cs.surfaceContainerHighest,
                        child: Icon(
                          Icons.chair,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    )
                  : Container(
                      color: cs.surfaceContainerHighest,
                      child: Icon(
                        Icons.chair,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
            ),
          ),

          // ── Details ────────────────────────────────────
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Name + score
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          f.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: cs.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (score > 0) ...[
                        const SizedBox(width: 4),
                        _ScoreBadge(score: score),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),

                  // Style
                  if (f.style.isNotEmpty)
                    Text(
                      f.style,
                      style: TextStyle(
                        fontSize: 11,
                        color: cs.onSurfaceVariant,
                      ),
                    ),

                  // Reasons (first reason only)
                  if (recommendation.reasons.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      recommendation.reasons.first,
                      style: TextStyle(
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                        color: cs.onSurfaceVariant,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ),

          // ── View in AR button ──────────────────────────
          if (onViewInAr != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: IconButton(
                onPressed: onViewInAr,
                icon: Icon(Icons.view_in_ar, color: cs.primary),
                tooltip: 'View in AR',
                style: IconButton.styleFrom(
                  backgroundColor: cs.primaryContainer.withValues(alpha: 0.4),
                  minimumSize: const Size(36, 36),
                  padding: EdgeInsets.zero,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Small pill showing the recommendation score as a percentage.
class _ScoreBadge extends StatelessWidget {
  const _ScoreBadge({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    Color badgeColor;
    if (score >= 80) {
      badgeColor = Colors.green;
    } else if (score >= 60) {
      badgeColor = Colors.orange;
    } else {
      badgeColor = cs.onSurfaceVariant;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$score%',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: badgeColor,
        ),
      ),
    );
  }
}
