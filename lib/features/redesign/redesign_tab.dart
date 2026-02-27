import 'package:flutter/material.dart';

import 'redesign_screen.dart';

/// Tab landing page for the Redesign feature.
///
/// Provides sample data so the user can preview the before/after slider.
/// In production this would accept URLs from the backend.
class RedesignTab extends StatelessWidget {
  const RedesignTab({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Redesign')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Hero icon ──────────────────────────────────
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(alpha: 0.3),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.auto_fix_high_rounded,
                  size: 56,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'AI Room Redesign',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Upload a room photo, choose a style, and get an\nAI-generated redesign to compare side by side.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 32),

              // ── Demo button ────────────────────────────────
              FilledButton.tonalIcon(
                onPressed: () => _openDemoPreview(context),
                icon: const Icon(Icons.compare_rounded),
                label: const Text('View Sample Comparison'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openDemoPreview(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const RedesignPreviewScreen(
          originalImageUrl:
              'https://images.unsplash.com/photo-1586023492125-27b2c045efd7?w=800',
          redesignedImageUrl:
              'https://images.unsplash.com/photo-1618219908412-a29a1bb7b86e?w=800',
          styleLabel: 'Modern Minimalist',
          modelUrls: [
            'https://github.com/KhronosGroup/glTF-Sample-Models/raw/master/2.0/Duck/glTF-Binary/Duck.glb',
          ],
        ),
      ),
    );
  }
}
