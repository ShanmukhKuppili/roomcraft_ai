import 'package:flutter/material.dart';

import '../../../core/models/ai_interaction_result.dart';

/// Displays structured room insights in a compact card.
class RoomInsightsCard extends StatelessWidget {
  const RoomInsightsCard({super.key, required this.insights});

  final RoomInsights insights;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.primary.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights, size: 16, color: cs.primary),
              const SizedBox(width: 6),
              Text(
                'Room Insights',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: cs.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (insights.roomType.isNotEmpty)
            _insightRow(Icons.meeting_room, 'Type', insights.roomType, cs),
          if (insights.style.isNotEmpty)
            _insightRow(Icons.style, 'Style', insights.style, cs),
          if (insights.spaceSize.isNotEmpty)
            _insightRow(Icons.square_foot, 'Size', insights.spaceSize, cs),
          if (insights.lighting.isNotEmpty)
            _insightRow(Icons.light_mode, 'Lighting', insights.lighting, cs),
          if (insights.colorScheme.isNotEmpty)
            _insightRow(Icons.palette, 'Colors', insights.colorScheme, cs),
          if (insights.existingFurniture.isNotEmpty)
            _insightRow(
              Icons.chair_alt,
              'Existing',
              insights.existingFurniture.join(', '),
              cs,
            ),
        ],
      ),
    );
  }

  Widget _insightRow(
    IconData icon,
    String label,
    String value,
    ColorScheme cs,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: cs.onSurfaceVariant),
          const SizedBox(width: 6),
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(fontSize: 12, color: cs.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}
