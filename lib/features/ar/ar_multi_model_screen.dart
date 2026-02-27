import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import '../../core/models/furniture_model.dart';

/// Displays multiple 3D models from AI recommendations using model_viewer_plus.
///
/// Shows a full-screen 3D viewer with a bottom horizontal carousel
/// to switch between recommended models. Each model supports AR via
/// Scene Viewer / WebXR — no Sceneform dependency.
class ArMultiModelScreen extends StatefulWidget {
  const ArMultiModelScreen({
    super.key,
    required this.furnitureItems,
    this.initialIndex = 0,
  });

  /// All recommended furniture items to visualize.
  final List<FurnitureModel> furnitureItems;

  /// Which model to show first.
  final int initialIndex;

  @override
  State<ArMultiModelScreen> createState() => _ArMultiModelScreenState();
}

class _ArMultiModelScreenState extends State<ArMultiModelScreen> {
  late int _selectedIndex;
  late final ScrollController _carouselController;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex.clamp(
      0,
      widget.furnitureItems.length - 1,
    );
    _carouselController = ScrollController();

    // Scroll to initial selection after layout
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToSelected(animate: false);
    });
  }

  @override
  void dispose() {
    _carouselController.dispose();
    super.dispose();
  }

  FurnitureModel get _current => widget.furnitureItems[_selectedIndex];

  void _selectItem(int index) {
    if (index == _selectedIndex) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedIndex = index);
    _scrollToSelected(animate: true);
  }

  void _scrollToSelected({required bool animate}) {
    if (!_carouselController.hasClients) return;
    // Each card is roughly 96 wide + 8 spacing
    final target = (_selectedIndex * 104.0) - 48.0;
    final clamped = target.clamp(
      0.0,
      _carouselController.position.maxScrollExtent,
    );
    if (animate) {
      _carouselController.animateTo(
        clamped,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _carouselController.jumpTo(clamped);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = widget.furnitureItems;

    return Scaffold(
      appBar: AppBar(
        title: Text(_current.name, overflow: TextOverflow.ellipsis),
        centerTitle: true,
        actions: [
          // Item counter badge
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text(
                '${_selectedIndex + 1} / ${items.length}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: cs.primary,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── 3D viewer ───────────────────────────────────
          Expanded(child: _buildModelViewer(cs)),

          // ── Bottom carousel ─────────────────────────────
          if (items.length > 1) _buildCarousel(cs),
        ],
      ),
    );
  }

  // ── 3D Model Viewer ─────────────────────────────────────

  Widget _buildModelViewer(ColorScheme cs) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: ModelViewer(
        key: ValueKey(_current.id),
        src: _current.fullModelUrl,
        alt: 'A 3D model of ${_current.name}',
        // AR support
        ar: true,
        arModes: const ['scene-viewer', 'webxr', 'quick-look'],
        // Controls
        autoRotate: true,
        autoRotateDelay: 1500,
        cameraControls: true,
        disableZoom: false,
        interactionPrompt: InteractionPrompt.auto,
        // Visual quality
        exposure: 1.0,
        shadowIntensity: 1.0,
        shadowSoftness: 0.8,
        // Camera
        cameraOrbit: '45deg 65deg auto',
        // Styling
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF1A1A2E)
            : const Color(0xFFF0F0F5),
        // Animations
        autoPlay: true,
      ),
    );
  }

  // ── Bottom Carousel ─────────────────────────────────────

  Widget _buildCarousel(ColorScheme cs) {
    return Container(
      height: 120,
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(
          top: BorderSide(color: cs.outlineVariant, width: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 8, bottom: 4),
            child: Text(
              'Recommended Models',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              controller: _carouselController,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: widget.furnitureItems.length,
              separatorBuilder: (context, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final item = widget.furnitureItems[index];
                final isSelected = index == _selectedIndex;
                return _CarouselCard(
                  item: item,
                  isSelected: isSelected,
                  onTap: () => _selectItem(index),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// CAROUSEL CARD
// ═══════════════════════════════════════════════════════════════
class _CarouselCard extends StatelessWidget {
  const _CarouselCard({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  final FurnitureModel item;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 80,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? cs.primary : cs.outlineVariant,
            width: isSelected ? 2.5 : 1,
          ),
          color: isSelected
              ? cs.primaryContainer.withValues(alpha: 0.3)
              : cs.surfaceContainerHighest,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Thumbnail
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: item.fullThumbnailUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: item.fullThumbnailUrl,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => _placeholder(cs),
                      errorWidget: (context, url, error) => _placeholder(cs),
                    )
                  : _placeholder(cs),
            ),
            const SizedBox(height: 4),
            // Name
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  color: isSelected ? cs.primary : cs.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder(ColorScheme cs) {
    return Container(
      width: 48,
      height: 48,
      color: cs.surfaceContainerHigh,
      child: Icon(Icons.chair, size: 24, color: cs.onSurfaceVariant),
    );
  }
}
