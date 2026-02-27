import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/ai_service.dart';
import '../../../core/api_service.dart';
import '../../../core/models/ai_interaction_result.dart';

// ── State ───────────────────────────────────────────────────
class RoomAnalysisState {
  const RoomAnalysisState({
    this.selectedImages = const [],
    this.isAnalyzing = false,
    this.result,
    this.errorMessage,
  });

  final List<File> selectedImages;
  final bool isAnalyzing;
  final AIInteractionResult? result;
  final String? errorMessage;

  bool get hasImages => selectedImages.isNotEmpty;
  bool get hasResult => result != null;

  RoomAnalysisState copyWith({
    List<File>? selectedImages,
    bool? isAnalyzing,
    AIInteractionResult? result,
    String? errorMessage,
    bool clearResult = false,
    bool clearError = false,
  }) {
    return RoomAnalysisState(
      selectedImages: selectedImages ?? this.selectedImages,
      isAnalyzing: isAnalyzing ?? this.isAnalyzing,
      result: clearResult ? null : (result ?? this.result),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

// ── Notifier ────────────────────────────────────────────────
class RoomAnalysisNotifier extends StateNotifier<RoomAnalysisState> {
  RoomAnalysisNotifier() : super(const RoomAnalysisState());

  final _picker = ImagePicker();
  final _aiService = AIService();

  /// Pick multiple images from gallery.
  Future<void> pickImages() async {
    try {
      final picked = await _picker.pickMultiImage(imageQuality: 80);
      if (picked.isNotEmpty) {
        final files = picked.map((xf) => File(xf.path)).toList();
        state = state.copyWith(
          selectedImages: [...state.selectedImages, ...files],
          clearError: true,
          clearResult: true,
        );
      }
    } catch (e) {
      state = state.copyWith(errorMessage: 'Failed to pick images: $e');
    }
  }

  /// Remove a single image from the selection.
  void removeImage(int index) {
    if (index < 0 || index >= state.selectedImages.length) return;
    final updated = List<File>.from(state.selectedImages)..removeAt(index);
    state = state.copyWith(selectedImages: updated);
  }

  /// Clear all selected images and reset.
  void reset() {
    state = const RoomAnalysisState();
  }

  /// Upload images and get AI analysis.
  Future<void> analyzeRoom({String userMessage = ''}) async {
    if (!state.hasImages) return;

    state = state.copyWith(
      isAnalyzing: true,
      clearError: true,
      clearResult: true,
    );

    try {
      final result = await _aiService.interactWithAI(
        userMessage: userMessage,
        imageFile: state.selectedImages.first,
        context: AIContext.roomAnalysis,
      );
      state = state.copyWith(isAnalyzing: false, result: result);
    } on ApiException catch (e) {
      state = state.copyWith(isAnalyzing: false, errorMessage: e.message);
    } catch (e) {
      state = state.copyWith(
        isAnalyzing: false,
        errorMessage: 'Analysis failed: $e',
      );
    }
  }

  @override
  void dispose() {
    _aiService.dispose();
    super.dispose();
  }
}

// ── Provider ────────────────────────────────────────────────
final roomAnalysisProvider =
    StateNotifierProvider.autoDispose<RoomAnalysisNotifier, RoomAnalysisState>(
      (ref) => RoomAnalysisNotifier(),
    );
