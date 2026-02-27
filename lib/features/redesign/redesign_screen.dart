import 'package:before_after/before_after.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../ar/ar_view_screen.dart';

/// Before ↔ After room redesign comparison with a draggable slider.
///
/// Accepts [originalImageUrl], [redesignedImageUrl], an optional
/// [styleLabel], and an optional list of [modelUrls] for AR navigation.
class RedesignPreviewScreen extends StatefulWidget {
  const RedesignPreviewScreen({
    super.key,
    required this.originalImageUrl,
    required this.redesignedImageUrl,
    this.styleLabel,
    this.modelUrls = const [],
  });

  final String originalImageUrl;
  final String redesignedImageUrl;
  final String? styleLabel;
  final List<String> modelUrls;

  @override
  State<RedesignPreviewScreen> createState() => _RedesignPreviewScreenState();
}

class _RedesignPreviewScreenState extends State<RedesignPreviewScreen>
    with SingleTickerProviderStateMixin {
  double _sliderValue = 0.5;

  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Redesign Preview'), centerTitle: true),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: Column(
          children: [
            // ── Style label chip ────────────────────────────
            if (widget.styleLabel != null && widget.styleLabel!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(
                  children: [
                    Icon(
                      Icons.style_rounded,
                      size: 20,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Chip(
                      label: Text(widget.styleLabel!),
                      backgroundColor: colorScheme.primaryContainer,
                      labelStyle: TextStyle(
                        color: colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                      side: BorderSide.none,
                    ),
                  ],
                ),
              ),

            // ── Before / After labels ───────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _Label(
                    text: 'Before',
                    icon: Icons.photo_outlined,
                    color: colorScheme.error,
                  ),
                  _Label(
                    text: 'After',
                    icon: Icons.auto_awesome,
                    color: colorScheme.primary,
                  ),
                ],
              ),
            ),

            // ── BeforeAfter slider ──────────────────────────
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: BeforeAfter(
                    value: _sliderValue,
                    onValueChanged: (v) => setState(() => _sliderValue = v),
                    thumbColor: colorScheme.primary,
                    trackColor: colorScheme.primary,
                    trackWidth: 3,
                    before: _buildImage(widget.originalImageUrl),
                    after: _buildImage(widget.redesignedImageUrl),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // ── Slider indicator ────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Row(
                children: [
                  Text(
                    'Original',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: _sliderValue,
                      onChanged: (v) => setState(() => _sliderValue = v),
                    ),
                  ),
                  Text(
                    'Redesigned',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            // ── View in AR button ───────────────────────────
            if (widget.modelUrls.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: _openAR,
                    icon: const Icon(Icons.view_in_ar),
                    label: const Text('View in AR'),
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              )
            else
              const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildImage(String url) {
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      placeholder: (_, _) => Container(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      errorWidget: (_, _, _) => Container(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.broken_image_outlined, size: 48),
            SizedBox(height: 8),
            Text('Failed to load image'),
          ],
        ),
      ),
    );
  }

  void _openAR() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ArViewScreen(modelUrls: widget.modelUrls),
      ),
    );
  }
}

// ── Small label widget ──────────────────────────────────────
class _Label extends StatelessWidget {
  const _Label({required this.text, required this.icon, required this.color});

  final String text;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
