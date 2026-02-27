import 'dart:io';

import 'package:ar_flutter_plugin/managers/ar_anchor_manager.dart';
import 'package:ar_flutter_plugin/managers/ar_location_manager.dart';
import 'package:ar_flutter_plugin/managers/ar_object_manager.dart';
import 'package:ar_flutter_plugin/managers/ar_session_manager.dart';
import 'package:ar_flutter_plugin/models/ar_anchor.dart';
import 'package:ar_flutter_plugin/models/ar_hittest_result.dart';
import 'package:ar_flutter_plugin/models/ar_node.dart';
import 'package:ar_flutter_plugin/datatypes/hittest_result_types.dart';
import 'package:ar_flutter_plugin/datatypes/node_types.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:vector_math/vector_math_64.dart';

import '../../../core/constants.dart';
import '../../../core/models/furniture_model.dart';

// ── Immutable UI state ──────────────────────────────────────
@immutable
class ArState {
  const ArState({
    this.placedNodeCount = 0,
    this.selectedModelIndex = 0,
    this.objectColor = const Color(0xFF6C63FF),
    this.objectScale = 0.2,
    this.multiPlacementEnabled = true,
    this.isLoading = true,
    this.isResolvingUrls = false,
    this.isPlacing = false,
    this.sessionReady = false,
    this.instructionText = 'Move your phone to detect surfaces',
    this.errorMessage,
    this.selectedNodeName,
    this.resolvedModelUrls = const [],
    this.furnitureItems = const [],
    this.diagnosticLog = const [],
  });

  final int placedNodeCount;
  final int selectedModelIndex;
  final Color objectColor;
  final double objectScale;
  final bool multiPlacementEnabled;
  final bool isLoading;
  final bool isResolvingUrls;
  final bool isPlacing;
  final bool sessionReady;
  final String instructionText;
  final String? errorMessage;
  final String? selectedNodeName;
  final List<String> resolvedModelUrls;
  final List<FurnitureModel> furnitureItems;

  /// On-screen diagnostic messages (visible in debug builds).
  final List<String> diagnosticLog;

  bool get canPlaceMore => placedNodeCount < AppConstants.arMaxObjects;
  bool get hasNodes => placedNodeCount > 0;
  bool get hasSelectedNode => selectedNodeName != null;
  bool get hasModels => resolvedModelUrls.isNotEmpty;
  String get selectedModelName {
    if (furnitureItems.isNotEmpty &&
        selectedModelIndex < furnitureItems.length) {
      return furnitureItems[selectedModelIndex].name;
    }
    return 'Model ${selectedModelIndex + 1}';
  }

  ArState copyWith({
    int? placedNodeCount,
    int? selectedModelIndex,
    Color? objectColor,
    double? objectScale,
    bool? multiPlacementEnabled,
    bool? isLoading,
    bool? isResolvingUrls,
    bool? isPlacing,
    bool? sessionReady,
    String? instructionText,
    String? errorMessage,
    String? selectedNodeName,
    List<String>? resolvedModelUrls,
    List<FurnitureModel>? furnitureItems,
    List<String>? diagnosticLog,
    bool clearError = false,
    bool clearSelection = false,
  }) {
    return ArState(
      placedNodeCount: placedNodeCount ?? this.placedNodeCount,
      selectedModelIndex: selectedModelIndex ?? this.selectedModelIndex,
      objectColor: objectColor ?? this.objectColor,
      objectScale: objectScale ?? this.objectScale,
      multiPlacementEnabled:
          multiPlacementEnabled ?? this.multiPlacementEnabled,
      isLoading: isLoading ?? this.isLoading,
      isResolvingUrls: isResolvingUrls ?? this.isResolvingUrls,
      isPlacing: isPlacing ?? this.isPlacing,
      sessionReady: sessionReady ?? this.sessionReady,
      instructionText: instructionText ?? this.instructionText,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      selectedNodeName: clearSelection
          ? null
          : (selectedNodeName ?? this.selectedNodeName),
      resolvedModelUrls: resolvedModelUrls ?? this.resolvedModelUrls,
      furnitureItems: furnitureItems ?? this.furnitureItems,
      diagnosticLog: diagnosticLog ?? this.diagnosticLog,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ArState &&
          runtimeType == other.runtimeType &&
          placedNodeCount == other.placedNodeCount &&
          selectedModelIndex == other.selectedModelIndex &&
          objectColor == other.objectColor &&
          objectScale == other.objectScale &&
          multiPlacementEnabled == other.multiPlacementEnabled &&
          isLoading == other.isLoading &&
          isResolvingUrls == other.isResolvingUrls &&
          isPlacing == other.isPlacing &&
          sessionReady == other.sessionReady &&
          instructionText == other.instructionText &&
          errorMessage == other.errorMessage &&
          selectedNodeName == other.selectedNodeName &&
          resolvedModelUrls == other.resolvedModelUrls;

  @override
  int get hashCode => Object.hash(
    placedNodeCount,
    selectedModelIndex,
    objectColor,
    objectScale,
    multiPlacementEnabled,
    isLoading,
    isResolvingUrls,
    isPlacing,
    sessionReady,
    instructionText,
    errorMessage,
    selectedNodeName,
  );
}

// ── State Notifier ──────────────────────────────────────────
class ArNotifier extends StateNotifier<ArState> {
  ArNotifier() : super(const ArState());

  ARSessionManager? _sessionManager;
  ARObjectManager? _objectManager;
  final List<ARNode> _nodes = [];
  final List<ARPlaneAnchor> _anchors = [];
  bool _isDisposed = false;

  final Map<String, String> _urlCache = {};
  final Set<String> _failedUrls = {};

  /// Maps remote URL → local file path for pre-downloaded GLB models.
  final Map<String, String> _localFileCache = {};

  // ── Logging helpers ───────────────────────────────────────
  /// Logs to both console (visible as I/flutter) AND on-screen diagnostic.
  void _log(String message) {
    debugPrint('[AR] $message');
    if (!_isDisposed) {
      final updated = [...state.diagnosticLog, message];
      // Keep last 20 entries to avoid memory bloat
      final trimmed = updated.length > 20
          ? updated.sublist(updated.length - 20)
          : updated;
      state = state.copyWith(diagnosticLog: trimmed);
    }
  }

  void _safeSetState(ArState Function(ArState s) updater) {
    if (_isDisposed) return;
    state = updater(state);
  }

  // ── GLB Pre-Download ──────────────────────────────────────
  /// Downloads a GLB file to the app's local storage for local AR loading.
  /// Returns the local filename on success, or null on failure.
  Future<String?> _downloadGlbToLocal(String url, String label) async {
    // Check cache first
    if (_localFileCache.containsKey(url)) {
      _log('📎 "$label" already downloaded locally');
      return _localFileCache[url];
    }

    try {
      _log('⬇️ Downloading "$label"...');

      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 60));

      if (response.statusCode != 200) {
        _log('❌ Download failed — HTTP ${response.statusCode}');
        return null;
      }

      final bytes = response.bodyBytes;
      final sizeMB = bytes.length / (1024 * 1024);
      _log('📦 Downloaded ${sizeMB.toStringAsFixed(1)}MB');

      // Generate a unique local filename from the URL
      final filename = '${url.hashCode.toRadixString(16)}.glb';

      // Get the app's data directory (where fileSystemAppFolderGLB looks)
      final dataDir = await _getAppFlutterDir();
      final file = File('${dataDir.path}/$filename');
      await file.writeAsBytes(bytes);

      _log('💾 Saved to: $filename');
      _localFileCache[url] = filename;
      return filename;
    } catch (e) {
      _log('❌ Download error: $e');
      return null;
    }
  }

  /// Gets the app_flutter directory that the AR plugin expects.
  Future<Directory> _getAppFlutterDir() async {
    // The ar_flutter_plugin native code constructs the path as:
    // context.getApplicationInfo().dataDir + "/app_flutter/"
    // In Flutter, this corresponds to the application documents directory.
    // We can find it by looking at the process info.
    final appDocDir = Directory(
      '/data/data/com.example.roomcraft_ai/app_flutter',
    );
    if (!await appDocDir.exists()) {
      await appDocDir.create(recursive: true);
    }
    return appDocDir;
  }

  // ── HTTP HEAD URL Validation ──────────────────────────────
  Future<bool> _validateModelUrl(String url, String label) async {
    if (_failedUrls.contains(url)) {
      _log('⏭️ Skip "$label" — previously failed');
      return false;
    }

    try {
      _log('🔍 Validating "$label"...');
      _log('   URL: $url');

      final response = await http
          .head(Uri.parse(url))
          .timeout(const Duration(seconds: 30));

      final status = response.statusCode;
      final contentType = response.headers['content-type'] ?? 'unknown';
      final contentLength = response.headers['content-length'] ?? '0';
      final sizeKB = (int.tryParse(contentLength) ?? 0) / 1024;

      _log(
        '📦 "$label" → HTTP $status, '
        'type=$contentType, '
        'size=${sizeKB.toStringAsFixed(1)}KB',
      );

      if (status == 200) {
        final sizeBytes = int.tryParse(contentLength) ?? 0;
        if (sizeBytes > AppConstants.arMaxGlbSizeBytes) {
          _log(
            '⚠️ "$label" is ${(sizeBytes / 1024 / 1024).toStringAsFixed(1)}MB — may be too large',
          );
        }
        return true;
      }

      _log('❌ "$label" FAILED — HTTP $status');
      if (status == 400 || status == 404) {
        _log(
          '   → File not found in bucket. Check model_path and bucket is PUBLIC.',
        );
      } else if (status == 403) {
        _log('   → Access denied. Make bucket PUBLIC in Supabase Dashboard.');
      }
      _failedUrls.add(url);
      return false;
    } catch (e) {
      _log('❌ "$label" FAILED — $e');
      _failedUrls.add(url);
      return false;
    }
  }

  // ── Configuration (raw URLs) ──────────────────────────────
  Future<void> configure({
    required List<String> modelUrls,
    Color? defaultColor,
  }) async {
    if (_isDisposed || modelUrls.isEmpty) return;

    _safeSetState(
      (s) => s.copyWith(
        isResolvingUrls: true,
        objectColor: defaultColor ?? s.objectColor,
        diagnosticLog: const [],
      ),
    );

    _log('━━━ Validating ${modelUrls.length} sample model(s) ━━━');

    final validated = <String>[];
    final failed = <String>[];

    for (int i = 0; i < modelUrls.length; i++) {
      if (_isDisposed) return;
      final url = modelUrls[i];
      final label = 'Sample ${i + 1}';

      if (await _validateModelUrl(url, label)) {
        validated.add(url);
        _log('✅ "$label" OK');
      } else {
        failed.add('Sample ${i + 1}');
      }
    }

    _log('━━━ Done: ${validated.length} OK, ${failed.length} FAILED ━━━');

    _safeSetState(
      (s) => s.copyWith(
        resolvedModelUrls: validated,
        isResolvingUrls: false,
        instructionText: validated.isEmpty
            ? 'No valid models found. Check URLs are accessible.'
            : '${validated.length} model(s) ready! Tap a surface to place.',
        errorMessage: failed.isNotEmpty
            ? '${failed.length} model(s) could not be loaded'
            : null,
      ),
    );
  }

  // ── Configuration (FurnitureModel from Supabase) ──────────
  Future<void> configureWithFurniture({
    required List<FurnitureModel> items,
    Color? defaultColor,
  }) async {
    if (_isDisposed || items.isEmpty) return;

    _safeSetState(
      (s) => s.copyWith(
        isResolvingUrls: true,
        furnitureItems: items,
        objectColor: defaultColor ?? s.objectColor,
        diagnosticLog: const [],
      ),
    );

    _log('━━━ Resolving ${items.length} model(s) ━━━');

    final resolved = <String>[];
    final skipped = <String>[];

    for (final item in items) {
      if (_isDisposed) return;

      if (item.modelUrl.isEmpty) {
        _log('⏭️ "${item.name}": empty modelUrl — skipped');
        skipped.add(item.name);
        continue;
      }

      try {
        final url = item.fullModelUrl;

        if (_urlCache.containsKey(url)) {
          resolved.add(_urlCache[url]!);
          _log('📎 "${item.name}" (cached)');
          continue;
        }

        _log('🔗 "${item.name}" → $url');

        final isValid = await _validateModelUrl(url, item.name);
        if (isValid) {
          _urlCache[url] = url;
          resolved.add(url);
          _log('✅ "${item.name}" OK');
        } else {
          skipped.add(item.name);
        }
      } catch (e) {
        _log('❌ "${item.name}" exception: $e');
        skipped.add(item.name);
      }
    }

    _log('━━━ Done: ${resolved.length} OK, ${skipped.length} skipped ━━━');

    String instruction;
    String? error;
    if (resolved.isEmpty && skipped.isNotEmpty) {
      instruction = 'No models loaded. Check URLs are accessible.';
      error = '${skipped.length} model(s) failed: ${skipped.join(", ")}';
    } else if (resolved.isEmpty) {
      instruction = 'No models available. Add furniture to your catalog.';
    } else {
      instruction =
          '${resolved.length} model(s) loaded! Move phone to detect surfaces.';
      error = skipped.isNotEmpty
          ? '${skipped.length} model(s) skipped: ${skipped.join(", ")}'
          : null;
    }

    _safeSetState(
      (s) => s.copyWith(
        resolvedModelUrls: resolved,
        isResolvingUrls: false,
        instructionText: instruction,
        errorMessage: error,
      ),
    );
  }

  // ── AR Session Init ───────────────────────────────────────
  void initializeManagers(
    ARSessionManager sessionManager,
    ARObjectManager objectManager,
    ARAnchorManager anchorManager,
    ARLocationManager locationManager,
  ) {
    _sessionManager = sessionManager;
    _objectManager = objectManager;

    _sessionManager!.onInitialize(
      showFeaturePoints: false,
      showPlanes: true,
      showWorldOrigin: false,
      handleTaps: true,
      handlePans: true,
      handleRotation: true,
    );
    _objectManager!.onInitialize();

    _sessionManager!.onPlaneOrPointTap = _onPlaneOrPointTap;
    _objectManager!.onNodeTap = _onNodeTap;
    _objectManager!.onPanStart = (_) {};
    _objectManager!.onPanChange = (_) {};
    _objectManager!.onPanEnd = (_, _) {};
    _objectManager!.onRotationStart = (_) {};
    _objectManager!.onRotationChange = (_) {};
    _objectManager!.onRotationEnd = (_, _) {};

    _safeSetState(
      (s) => s.copyWith(
        isLoading: false,
        sessionReady: true,
        instructionText: s.hasModels
            ? 'Tap on a surface to place furniture'
            : 'Waiting for models to load…',
      ),
    );

    _log(
      'AR session initialized (${state.resolvedModelUrls.length} models ready)',
    );
  }

  // ── Tap to Place ──────────────────────────────────────────
  Future<void> _onPlaneOrPointTap(List<ARHitTestResult> results) async {
    if (_isDisposed || state.isPlacing) return;
    if (!state.canPlaceMore) {
      _safeSetState(
        (s) => s.copyWith(
          instructionText:
              'Max ${AppConstants.arMaxObjects} objects. Remove one first.',
        ),
      );
      return;
    }
    if (!state.hasModels || _objectManager == null) return;

    final modelUrls = state.resolvedModelUrls;
    final modelIndex = state.selectedModelIndex.clamp(0, modelUrls.length - 1);

    final planeHit = results.cast<ARHitTestResult?>().firstWhere(
      (r) => r!.type == ARHitTestResultType.plane,
      orElse: () => results.isNotEmpty ? results.first : null,
    );
    if (planeHit == null) return;

    _safeSetState((s) => s.copyWith(isPlacing: true));

    final anchor = ARPlaneAnchor(transformation: planeHit.worldTransform);
    final scale = state.objectScale;
    final uri = modelUrls[modelIndex];

    _log('📍 Placing model $modelIndex: $uri (scale=$scale)');

    try {
      // Pre-download the GLB to local storage, then load locally.
      // This bypasses Sceneform's unreliable URL fetching.
      final localFilename = await _downloadGlbToLocal(uri, 'Model $modelIndex');

      if (_isDisposed) return;

      if (localFilename == null) {
        _safeSetState(
          (s) => s.copyWith(
            isPlacing: false,
            errorMessage: 'Failed to download model. Check network connection.',
          ),
        );
        return;
      }

      final node = ARNode(
        type: NodeType.fileSystemAppFolderGLB,
        uri: localFilename,
        scale: Vector3(scale, scale, scale),
        position: Vector3.zero(),
        rotation: Vector4(1, 0, 0, 0),
      );

      final added = await _objectManager!.addNode(node, planeAnchor: anchor);

      if (_isDisposed) return;

      if (added == false) {
        _log(
          '❌ Sceneform could not parse the GLB file.\n'
          '   The model format may not be compatible.',
        );
        _safeSetState(
          (s) => s.copyWith(
            isPlacing: false,
            errorMessage:
                'Sceneform cannot parse this GLB format. '
                'Try re-exporting the model without Draco compression.',
          ),
        );
        return;
      }

      // Success
      _nodes.add(node);
      _anchors.add(anchor);
      _safeSetState(
        (s) => s.copyWith(
          isPlacing: false,
          placedNodeCount: _nodes.length,
          instructionText: s.multiPlacementEnabled
              ? 'Tap to place more (${_nodes.length}/${AppConstants.arMaxObjects})'
              : 'Object placed! Drag to move.',
          clearError: true,
        ),
      );
      _log(
        '✅ Placed "${node.name}" '
        '(${_nodes.length}/${AppConstants.arMaxObjects})',
      );
    } catch (e) {
      _log('❌ addNode threw: $e');
      _safeSetState(
        (s) => s.copyWith(
          isPlacing: false,
          errorMessage: 'Failed to place object: $e',
        ),
      );
    }
  }

  void _onNodeTap(List<String> names) {
    if (_isDisposed) return;
    if (names.isNotEmpty) {
      _safeSetState(
        (s) => s.copyWith(
          selectedNodeName: names.first,
          instructionText: 'Selected! Tap Color to change · Drag to move',
        ),
      );
    } else {
      _safeSetState(
        (s) => s.copyWith(
          clearSelection: true,
          instructionText: 'Tap an object to select, or tap a surface to place',
        ),
      );
    }
  }

  // ── Actions ───────────────────────────────────────────────
  void _safeRemoveNode(ARNode node) {
    try {
      _objectManager?.removeNode(node);
    } catch (e) {
      _log('Error removing node ${node.name}: $e');
    }
  }

  void undoLast() {
    if (_isDisposed || _nodes.isEmpty) return;
    final removed = _nodes.removeLast();
    _safeRemoveNode(removed);
    if (_anchors.isNotEmpty) _anchors.removeLast();
    final wasSelected = removed.name == state.selectedNodeName;
    _safeSetState(
      (s) => s.copyWith(
        placedNodeCount: _nodes.length,
        clearSelection: wasSelected,
        instructionText: 'Removed last object. ${_nodes.length} remaining.',
      ),
    );
  }

  void clearAll() {
    if (_isDisposed) return;
    for (final node in _nodes) {
      _safeRemoveNode(node);
    }
    _nodes.clear();
    _anchors.clear();
    _safeSetState(
      (s) => s.copyWith(
        placedNodeCount: 0,
        clearSelection: true,
        instructionText: 'All cleared. Tap a surface to start.',
      ),
    );
  }

  void toggleMultiPlacement() {
    if (_isDisposed) return;
    _safeSetState(
      (s) => s.copyWith(
        multiPlacementEnabled: !s.multiPlacementEnabled,
        instructionText: !s.multiPlacementEnabled
            ? 'Multi-placement ON'
            : 'Multi-placement OFF',
      ),
    );
  }

  void setColor(Color color) {
    if (_isDisposed) return;
    _safeSetState((s) => s.copyWith(objectColor: color));
  }

  void deselectNode() {
    if (_isDisposed) return;
    _safeSetState(
      (s) => s.copyWith(
        clearSelection: true,
        instructionText: 'Deselected. Tap an object to select it.',
      ),
    );
  }

  void updateScale(double scale) {
    if (_isDisposed) return;
    _safeSetState(
      (s) => s.copyWith(
        objectScale: scale.clamp(
          AppConstants.arMinScale,
          AppConstants.arMaxScale,
        ),
      ),
    );
  }

  void selectModel(int index) {
    if (_isDisposed) return;
    if (index >= 0 && index < state.resolvedModelUrls.length) {
      _safeSetState((s) => s.copyWith(selectedModelIndex: index));
    }
  }

  // ── Dispose ───────────────────────────────────────────────
  @override
  void dispose() {
    _isDisposed = true;
    for (final node in _nodes) {
      try {
        _objectManager?.removeNode(node);
      } catch (_) {}
    }
    _nodes.clear();
    _anchors.clear();
    _urlCache.clear();
    _failedUrls.clear();
    _sessionManager?.dispose();
    _sessionManager = null;
    _objectManager = null;
    debugPrint('[AR] Session disposed');
    super.dispose();
  }
}

// ── Provider ────────────────────────────────────────────────
final arProvider = StateNotifierProvider.autoDispose<ArNotifier, ArState>(
  (ref) => ArNotifier(),
);
