import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';

import '../../../core/constants.dart';
import '../providers/ar_state.dart';

/// Bottom toolbar for the AR view with undo, clear, multi-toggle,
/// bottom-sheet color picker, and scale slider.
class ArToolbar extends StatelessWidget {
  const ArToolbar({super.key, required this.arState, required this.notifier});

  final ArState arState;
  final ArNotifier notifier;

  // ── Bottom Sheet Color Picker ─────────────────────────────
  void _showColorBottomSheet(BuildContext context) {
    Color tempColor = arState.objectColor;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Container(
          decoration: BoxDecoration(
            color: Theme.of(ctx).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Handle ──────────────────────────────────────
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(
                    ctx,
                  ).colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),

              // ── Title + selected swatch preview ─────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Text(
                      'Object Color',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    // Animated color swatch preview
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: tempColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Theme.of(ctx).colorScheme.outline,
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: tempColor.withValues(alpha: 0.4),
                            blurRadius: 8,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // ── Color picker grid ───────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: BlockPicker(
                  pickerColor: tempColor,
                  onColorChanged: (color) {
                    setSheetState(() => tempColor = color);
                    notifier.setColor(color);
                  },
                  layoutBuilder: (ctx, colors, child) {
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [for (final c in colors) child(c)],
                    );
                  },
                  itemBuilder: (color, isSelected, onTap) {
                    return GestureDetector(
                      onTap: onTap,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOut,
                        width: isSelected ? 44 : 38,
                        height: isSelected ? 44 : 38,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: isSelected
                              ? Border.all(
                                  color: Theme.of(ctx).colorScheme.onSurface,
                                  width: 3,
                                )
                              : null,
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: color.withValues(alpha: 0.5),
                                    blurRadius: 10,
                                    spreadRadius: 2,
                                  ),
                                ]
                              : null,
                        ),
                        child: isSelected
                            ? Icon(
                                Icons.check,
                                color: _contrastColor(color),
                                size: 20,
                              )
                            : null,
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 20),

              // ── Done button ─────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Done'),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  /// Returns white or black depending on the luminance of [color].
  static Color _contrastColor(Color color) =>
      color.computeLuminance() > 0.5 ? Colors.black : Colors.white;

  @override
  Widget build(BuildContext context) {
    final colorEnabled = arState.hasSelectedNode;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Colors.black87, Colors.transparent],
        ),
      ),
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: 24,
        bottom: MediaQuery.of(context).padding.bottom + 12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Scale Slider ──────────────────────────────────
          Row(
            children: [
              const Icon(Icons.zoom_out, color: Colors.white70, size: 20),
              Expanded(
                child: Slider(
                  value: arState.objectScale,
                  min: AppConstants.arMinScale,
                  max: AppConstants.arMaxScale,
                  divisions: 14,
                  label: arState.objectScale.toStringAsFixed(2),
                  onChanged: notifier.updateScale,
                ),
              ),
              const Icon(Icons.zoom_in, color: Colors.white70, size: 20),
            ],
          ),

          const SizedBox(height: 4),

          // ── Action Buttons ────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _ToolbarButton(
                icon: Icons.undo_rounded,
                label: 'Undo',
                enabled: arState.hasNodes,
                onTap: notifier.undoLast,
              ),
              _ToolbarButton(
                icon: Icons.delete_sweep_rounded,
                label: 'Clear',
                enabled: arState.hasNodes,
                onTap: notifier.clearAll,
              ),
              _ToolbarButton(
                icon: arState.multiPlacementEnabled
                    ? Icons.layers
                    : Icons.layers_clear,
                label: arState.multiPlacementEnabled ? 'Multi' : 'Single',
                enabled: true,
                onTap: notifier.toggleMultiPlacement,
                active: arState.multiPlacementEnabled,
              ),
              _ToolbarButton(
                icon: Icons.palette_rounded,
                label: colorEnabled ? 'Color' : 'Select first',
                enabled: colorEnabled,
                onTap: () => _showColorBottomSheet(context),
                color: colorEnabled ? arState.objectColor : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Individual toolbar button ───────────────────────────────
class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
    this.active = false,
    this.color,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;
  final bool active;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fgColor = enabled ? Colors.white : Colors.white38;

    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: active ? Colors.white24 : Colors.black38,
              borderRadius: BorderRadius.circular(14),
              border: color != null
                  ? Border.all(color: color!, width: 2.5)
                  : null,
            ),
            child: Icon(icon, color: fgColor, size: 24),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(color: fgColor, fontSize: 10),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
