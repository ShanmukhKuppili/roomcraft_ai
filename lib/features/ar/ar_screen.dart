import 'dart:developer' as dev;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/furniture_service.dart';
import 'model_viewer_screen.dart';

/// AR tab entry – shows a launch card; tapping it opens the 3D model viewer
/// with AR support via Google Scene Viewer.
class ArScreen extends ConsumerStatefulWidget {
  const ArScreen({super.key});

  @override
  ConsumerState<ArScreen> createState() => _ArScreenState();
}

class _ArScreenState extends ConsumerState<ArScreen> {
  bool _isLoadingCatalog = false;

  // Sample GLB model URLs for testing.
  static const _sampleModelUrl =
      'https://raw.githubusercontent.com/KhronosGroup/glTF-Sample-Models/master/2.0/Duck/glTF-Binary/Duck.glb';

  Future<void> _loadCatalogAndOpenAR() async {
    setState(() => _isLoadingCatalog = true);

    try {
      final items = await FurnitureService().fetchFurniture();

      if (!mounted) return;

      if (items.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No furniture found in catalog.')),
        );
        setState(() => _isLoadingCatalog = false);
        return;
      }

      // Open the first furniture item in the 3D viewer
      // (or show a selection dialog for multiple items)
      _showFurnitureSelector(items);
    } catch (e) {
      dev.log('Failed to load catalog: $e', name: 'ArScreen');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to load catalog: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingCatalog = false);
      }
    }
  }

  void _showFurnitureSelector(List items) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.5,
          maxChildSize: 0.85,
          minChildSize: 0.3,
          expand: false,
          builder: (context, scrollController) {
            return Column(
              children: [
                // Handle bar
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[400],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Text(
                    'Select Furniture to View',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.primaryContainer,
                            child: Icon(
                              Icons.chair,
                              color: Theme.of(
                                context,
                              ).colorScheme.onPrimaryContainer,
                            ),
                          ),
                          title: Text(item.name),
                          subtitle: Text('${item.category} • ${item.style}'),
                          trailing: const Icon(Icons.view_in_ar_rounded),
                          onTap: () {
                            Navigator.pop(context); // close bottom sheet
                            Navigator.of(this.context).push(
                              MaterialPageRoute(
                                builder: (_) => ModelViewerScreen(
                                  modelUrl: item.fullModelUrl,
                                  modelName: item.name,
                                  furniture: item,
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('AR View')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.view_in_ar_rounded,
                size: 80,
                color: colorScheme.primary,
              ),
              const SizedBox(height: 24),
              Text(
                'View Furniture in 3D & AR',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Browse models from the catalog or try a sample.\n'
                'Tap the AR icon in the viewer to place in your room.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 32),

              // ── Load from Backend Catalog ──────────────────────
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isLoadingCatalog ? null : _loadCatalogAndOpenAR,
                  icon: _isLoadingCatalog
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white70,
                          ),
                        )
                      : const Icon(Icons.cloud_download_rounded),
                  label: Text(
                    _isLoadingCatalog
                        ? 'Loading catalog…'
                        : 'Load from Backend Catalog',
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // ── Try Sample Model ─────────────────────────────
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const ModelViewerScreen(
                          modelUrl: _sampleModelUrl,
                          modelName: 'Sample Duck',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.camera_alt_rounded),
                  label: const Text('Try Sample Model'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
