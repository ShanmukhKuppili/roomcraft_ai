import 'package:ar_flutter_plugin/widgets/ar_view.dart';
import 'package:ar_flutter_plugin/datatypes/config_planedetection.dart';
import 'package:ar_flutter_plugin/managers/ar_anchor_manager.dart';
import 'package:ar_flutter_plugin/managers/ar_location_manager.dart';
import 'package:ar_flutter_plugin/managers/ar_object_manager.dart';
import 'package:ar_flutter_plugin/managers/ar_session_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/models/furniture_model.dart';
import '../../core/widgets/loading_widget.dart';
import 'providers/ar_state.dart';
import 'widgets/ar_toolbar.dart';
import 'widgets/ar_instruction_overlay.dart';

/// Full-screen AR experience with plane detection, tap-to-place,
/// multi-object support, gestures, and a bottom toolbar.
///
/// Accepts either [furnitureItems] (Supabase-backed) or [modelUrls] (raw URLs).
class ArViewScreen extends ConsumerStatefulWidget {
  const ArViewScreen({
    super.key,
    this.modelUrls = const [],
    this.furnitureItems,
    this.defaultColor,
  });

  /// Raw GLB URLs (backward compat for room analysis / redesign flows).
  final List<String> modelUrls;

  /// Supabase-backed furniture models. If provided, takes priority over [modelUrls].
  final List<FurnitureModel>? furnitureItems;

  final Color? defaultColor;

  @override
  ConsumerState<ArViewScreen> createState() => _ArViewScreenState();
}

class _ArViewScreenState extends ConsumerState<ArViewScreen> {
  double _baseScale = 0.2;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifier = ref.read(arProvider.notifier);

      if (widget.furnitureItems != null && widget.furnitureItems!.isNotEmpty) {
        // Supabase path: resolve URLs from FurnitureModel
        notifier.configureWithFurniture(
          items: widget.furnitureItems!,
          defaultColor: widget.defaultColor,
        );
      } else {
        // Backward compat: use raw URLs
        notifier.configure(
          modelUrls: widget.modelUrls,
          defaultColor: widget.defaultColor,
        );
      }
    });
  }

  // ── AR Callback ───────────────────────────────────────────
  void _onARViewCreated(
    ARSessionManager sessionManager,
    ARObjectManager objectManager,
    ARAnchorManager anchorManager,
    ARLocationManager locationManager,
  ) {
    if (!mounted) return;
    try {
      ref
          .read(arProvider.notifier)
          .initializeManagers(
            sessionManager,
            objectManager,
            anchorManager,
            locationManager,
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('AR init failed: $e')));
      }
    }
  }

  // ── Pinch-to-Scale ────────────────────────────────────────
  void _onScaleStart(ScaleStartDetails details) {
    if (details.pointerCount == 2) {
      _baseScale = ref.read(arProvider).objectScale;
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (details.pointerCount == 2) {
      final newScale = (_baseScale * details.scale).clamp(
        AppConstants.arMinScale,
        AppConstants.arMaxScale,
      );
      ref.read(arProvider.notifier).updateScale(newScale);
    }
  }

  @override
  Widget build(BuildContext context) {
    final arState = ref.watch(arProvider);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'AR View',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        actions: [
          // Node counter badge
          if (arState.hasNodes)
            Center(
              child: Container(
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${arState.placedNodeCount}/${AppConstants.arMaxObjects}',
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          // ── AR camera view ──────────────────────────────────
          // RepaintBoundary isolates the AR view's rendering from
          // overlay widgets, reducing unnecessary repaints.
          RepaintBoundary(
            child: GestureDetector(
              onScaleStart: _onScaleStart,
              onScaleUpdate: _onScaleUpdate,
              child: ARView(
                onARViewCreated: _onARViewCreated,
                planeDetectionConfig: PlaneDetectionConfig.horizontal,
              ),
            ),
          ),

          // ── URL resolving overlay ─────────────────────────
          if (arState.isResolvingUrls)
            const Positioned.fill(child: _ResolvingOverlay()),

          // ── Loading overlay ────────────────────────────────
          if (arState.isLoading && !arState.isResolvingUrls)
            const Positioned.fill(child: _LoadingOverlay()),

          // ── Placing overlay ────────────────────────────────
          if (arState.isPlacing)
            const Positioned.fill(child: _PlacingOverlay()),

          // ── Instruction overlay ────────────────────────────
          if (arState.sessionReady)
            ArInstructionOverlay(text: arState.instructionText),

          // ── Error banner ───────────────────────────────────
          if (arState.errorMessage != null)
            _ErrorBanner(message: arState.errorMessage!),

          // ── Model selector chips ───────────────────────────
          if (arState.sessionReady && arState.resolvedModelUrls.length > 1)
            Positioned(
              top: MediaQuery.of(context).padding.top + 56,
              left: 0,
              right: 0,
              child: _ModelSelectorBar(
                arState: arState,
                notifier: ref.read(arProvider.notifier),
              ),
            ),

          // ── Bottom toolbar ─────────────────────────────────
          if (arState.sessionReady)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: ArToolbar(
                arState: arState,
                notifier: ref.read(arProvider.notifier),
              ),
            ),

          // ── Debug diagnostic panel (debug builds only) ─────
          if (kDebugMode && arState.diagnosticLog.isNotEmpty)
            Positioned(
              left: 8,
              right: 8,
              bottom: MediaQuery.of(context).padding.bottom + 140,
              child: _DiagnosticPanel(entries: arState.diagnosticLog),
            ),
        ],
      ),
    );
  }
}

// ── Extracted const-friendly widgets ────────────────────────

class _LoadingOverlay extends StatelessWidget {
  const _LoadingOverlay();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Colors.black87,
      child: Center(child: LoadingWidget(message: 'Starting AR session…')),
    );
  }
}

class _PlacingOverlay extends StatelessWidget {
  const _PlacingOverlay();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black54,
      child: const Center(child: LoadingWidget(message: 'Placing model…')),
    );
  }
}

class _ResolvingOverlay extends StatelessWidget {
  const _ResolvingOverlay();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black87,
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 16),
            Text(
              'Loading furniture models…',
              style: TextStyle(color: Colors.white70, fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 60,
      left: 16,
      right: 16,
      child: Material(
        borderRadius: BorderRadius.circular(12),
        color: Theme.of(context).colorScheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            message,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onErrorContainer,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Model selector chip bar ─────────────────────────────────
class _ModelSelectorBar extends StatelessWidget {
  const _ModelSelectorBar({required this.arState, required this.notifier});

  final ArState arState;
  final ArNotifier notifier;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: arState.resolvedModelUrls.length,
        itemBuilder: (context, index) {
          final isSelected = index == arState.selectedModelIndex;
          final label =
              arState.furnitureItems.isNotEmpty &&
                  index < arState.furnitureItems.length
              ? arState.furnitureItems[index].name
              : 'Model ${index + 1}';

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.white70,
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
              selected: isSelected,
              onSelected: (_) => notifier.selectModel(index),
              backgroundColor: Colors.black54,
              selectedColor: Theme.of(context).colorScheme.primary,
              side: BorderSide.none,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
          );
        },
      ),
    );
  }
}

// ── Debug diagnostic panel ──────────────────────────────────
class _DiagnosticPanel extends StatelessWidget {
  const _DiagnosticPanel({required this.entries});

  final List<String> entries;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxHeight: 180),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.5)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(10, 6, 10, 2),
            child: Text(
              '🔧 Diagnostic',
              style: TextStyle(
                color: Colors.amber,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const Divider(height: 1, color: Colors.white24),
          Flexible(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              shrinkWrap: true,
              itemCount: entries.length,
              itemBuilder: (_, i) => Text(
                entries[i],
                style: TextStyle(
                  color: entries[i].contains('❌')
                      ? Colors.redAccent
                      : entries[i].contains('✅')
                      ? Colors.greenAccent
                      : entries[i].contains('⚠️')
                      ? Colors.orangeAccent
                      : Colors.white70,
                  fontSize: 10,
                  height: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
