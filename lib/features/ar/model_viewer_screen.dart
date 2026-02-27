import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import '../../core/models/furniture_model.dart';

/// Enhanced 3D model viewer with AR support, info sheet, and gesture tutorial.
/// Uses Google's model-viewer engine — supports ALL GLB features.
class ModelViewerScreen extends StatefulWidget {
  const ModelViewerScreen({
    super.key,
    required this.modelUrl,
    this.modelName = '3D Model',
    this.furniture,
    this.heroTag,
  });

  /// Full HTTP URL to the GLB model.
  final String modelUrl;

  /// Display name shown in the AppBar.
  final String modelName;

  /// Optional full furniture model for showing details in info sheet.
  final FurnitureModel? furniture;

  /// Hero animation tag for smooth transition from catalog.
  final String? heroTag;

  @override
  State<ModelViewerScreen> createState() => _ModelViewerScreenState();
}

class _ModelViewerScreenState extends State<ModelViewerScreen>
    with SingleTickerProviderStateMixin {
  bool _isFullscreen = false;
  bool _showGestureTutorial = true;
  late AnimationController _tutorialAnimController;
  late Animation<double> _tutorialOpacity;

  @override
  void initState() {
    super.initState();
    _tutorialAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _tutorialOpacity = CurvedAnimation(
      parent: _tutorialAnimController,
      curve: Curves.easeOut,
    );
    _tutorialAnimController.forward();

    // Auto-dismiss tutorial after 5 seconds
    Future.delayed(const Duration(seconds: 5), _dismissTutorial);
  }

  @override
  void dispose() {
    _tutorialAnimController.dispose();
    super.dispose();
  }

  void _dismissTutorial() {
    if (!mounted || !_showGestureTutorial) return;
    _tutorialAnimController.reverse().then((_) {
      if (mounted) setState(() => _showGestureTutorial = false);
    });
  }

  void _toggleFullscreen() {
    HapticFeedback.lightImpact();
    setState(() => _isFullscreen = !_isFullscreen);
    if (_isFullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (_isFullscreen) {
          SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        }
      },
      child: Scaffold(
        extendBodyBehindAppBar: _isFullscreen,
        appBar: _isFullscreen
            ? null
            : AppBar(
                title: Text(widget.modelName),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.fullscreen),
                    tooltip: 'Fullscreen',
                    onPressed: _toggleFullscreen,
                  ),
                  if (widget.furniture != null)
                    IconButton(
                      icon: const Icon(Icons.info_outline),
                      tooltip: 'Details',
                      onPressed: () => _showInfoSheet(context),
                    ),
                ],
              ),
        body: Stack(
          children: [
            // ── 3D Model Viewer (direct URL, no download) ──
            _buildModelViewer(),

            // Gesture Tutorial Overlay
            if (_showGestureTutorial)
              Positioned.fill(
                child: FadeTransition(
                  opacity: _tutorialOpacity,
                  child: _GestureTutorialOverlay(onDismiss: _dismissTutorial),
                ),
              ),

            // AR Hint
            if (!_isFullscreen && !_showGestureTutorial)
              Positioned(
                bottom: 80,
                left: 16,
                right: 16,
                child: _ArHintCard(colorScheme: colorScheme),
              ),

            // Fullscreen exit FAB
            if (_isFullscreen)
              Positioned(
                top: MediaQuery.of(context).padding.top + 12,
                right: 12,
                child: FloatingActionButton.small(
                  onPressed: _toggleFullscreen,
                  backgroundColor: Colors.black45,
                  child: const Icon(Icons.fullscreen_exit, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildModelViewer() {
    final heroTag = widget.heroTag;
    final viewer = ModelViewer(
      src: widget.modelUrl,
      alt: 'A 3D model of ${widget.modelName}',
      // ── AR ────────────────────────────────────────────
      ar: true,
      arModes: const ['scene-viewer', 'webxr', 'quick-look'],
      // ── Controls ──────────────────────────────────────
      autoRotate: true,
      autoRotateDelay: 2000,
      cameraControls: true,
      disableZoom: false,
      interactionPrompt: InteractionPrompt.auto,
      // ── Visual Quality ────────────────────────────────
      exposure: 1.0,
      shadowIntensity: 1.0,
      shadowSoftness: 0.8,
      // ── Camera ────────────────────────────────────────
      cameraOrbit: '45deg 65deg auto',
      minCameraOrbit: 'auto auto auto',
      maxCameraOrbit: 'auto auto auto',
      // ── Styling ───────────────────────────────────────
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF1A1A2E)
          : const Color(0xFFF0F0F5),
      // ── Animations ────────────────────────────────────
      autoPlay: true,
    );

    if (heroTag != null) {
      return Hero(tag: heroTag, child: viewer);
    }
    return viewer;
  }

  void _showInfoSheet(BuildContext context) {
    HapticFeedback.mediumImpact();
    final furniture = widget.furniture;
    if (furniture == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _FurnitureInfoSheet(furniture: furniture),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// GESTURE TUTORIAL OVERLAY
// ═══════════════════════════════════════════════════════════════
class _GestureTutorialOverlay extends StatelessWidget {
  const _GestureTutorialOverlay({required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onDismiss,
      behavior: HitTestBehavior.translucent,
      child: Container(
        color: Colors.black38,
        child: Center(
          child: Card(
            color: Colors.black87,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Rotate gesture
                  _GestureHint(
                    icon: Icons.touch_app_rounded,
                    label: 'Drag to Rotate',
                  ),
                  const SizedBox(height: 20),
                  // Pinch gesture
                  _GestureHint(
                    icon: Icons.pinch_rounded,
                    label: 'Pinch to Zoom',
                  ),
                  const SizedBox(height: 20),
                  // AR gesture
                  _GestureHint(
                    icon: Icons.view_in_ar_rounded,
                    label: 'Tap AR icon to Place',
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Tap anywhere to dismiss',
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GestureHint extends StatelessWidget {
  const _GestureHint({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.white, size: 28),
        const SizedBox(width: 14),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// AR HINT CARD
// ═══════════════════════════════════════════════════════════════
class _ArHintCard extends StatelessWidget {
  const _ArHintCard({required this.colorScheme});

  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: colorScheme.primaryContainer.withValues(alpha: 0.92),
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(
              Icons.view_in_ar_rounded,
              color: colorScheme.onPrimaryContainer,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Tap the AR icon to place in your room',
                style: TextStyle(
                  color: colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w500,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// FURNITURE INFO BOTTOM SHEET
// ═══════════════════════════════════════════════════════════════
class _FurnitureInfoSheet extends StatelessWidget {
  const _FurnitureInfoSheet({required this.furniture});

  final FurnitureModel furniture;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return DraggableScrollableSheet(
      initialChildSize: 0.45,
      maxChildSize: 0.7,
      minChildSize: 0.3,
      expand: false,
      builder: (context, scrollController) {
        return SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle bar
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // ── Name & Style ─────────────────────────────
              Text(
                furniture.name,
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  _Chip(
                    label: furniture.category,
                    icon: Icons.category_outlined,
                    colorScheme: colorScheme,
                  ),
                  if (furniture.style.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    _Chip(
                      label: furniture.style,
                      icon: Icons.style_outlined,
                      colorScheme: colorScheme,
                    ),
                  ],
                ],
              ),

              // ── Description ──────────────────────────────
              if (furniture.description.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  'Description',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  furniture.description,
                  style: textTheme.bodyMedium?.copyWith(
                    height: 1.5,
                    color: colorScheme.onSurface.withValues(alpha: 0.8),
                  ),
                ),
              ],

              // ── Dimensions ───────────────────────────────
              if (furniture.dimensions != null) ...[
                const SizedBox(height: 18),
                Text(
                  'Dimensions',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                _DimensionsRow(dimensions: furniture.dimensions!),
              ],

              // ── Available Colors ─────────────────────────
              if (furniture.availableColors.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  'Available Colors',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: furniture.availableColors
                      .map((c) => _ColorSwatch(color: c))
                      .toList(),
                ),
              ],

              // ── Tags ─────────────────────────────────────
              if (furniture.tags.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  'Tags',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: furniture.tags
                      .map(
                        (t) => Chip(
                          label: Text(t, style: const TextStyle(fontSize: 12)),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

// ── Styled chip ─────────────────────────────────────────────
class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.icon,
    required this.colorScheme,
  });

  final String label;
  final IconData icon;
  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: colorScheme.onSecondaryContainer),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSecondaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Dimensions row ──────────────────────────────────────────
class _DimensionsRow extends StatelessWidget {
  const _DimensionsRow({required this.dimensions});

  final Map<String, double> dimensions;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        _DimTile(
          label: 'Width',
          value: '${dimensions['width']?.toStringAsFixed(1) ?? '-'}m',
          icon: Icons.swap_horiz,
          colorScheme: colorScheme,
        ),
        const SizedBox(width: 12),
        _DimTile(
          label: 'Depth',
          value: '${dimensions['depth']?.toStringAsFixed(1) ?? '-'}m',
          icon: Icons.straight,
          colorScheme: colorScheme,
        ),
        const SizedBox(width: 12),
        _DimTile(
          label: 'Height',
          value: '${dimensions['height']?.toStringAsFixed(1) ?? '-'}m',
          icon: Icons.height,
          colorScheme: colorScheme,
        ),
      ],
    );
  }
}

class _DimTile extends StatelessWidget {
  const _DimTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.colorScheme,
  });

  final String label;
  final String value;
  final IconData icon;
  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: colorScheme.primary),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: colorScheme.onSurface,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Color swatch ────────────────────────────────────────────
class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.3),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}
