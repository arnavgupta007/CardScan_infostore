import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/ocr_service.dart';

/// Up to two selected image paths: front first, then optional back.
final capturedImageProvider =
    NotifierProvider<CapturedImagesNotifier, List<String>>(
  CapturedImagesNotifier.new,
);

class CapturedImagesNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => const [];

  void add(String path) {
    if (state.length >= 2) return;
    state = [...state, path];
  }

  void clear() => state = const [];
}

/// Processes the currently selected front and optional back images.
final ocrResultProvider = AsyncNotifierProvider<OcrResultNotifier, OcrResult>(
  OcrResultNotifier.new,
);

class OcrResultNotifier extends AsyncNotifier<OcrResult> {
  final OcrService _ocrService = OcrService();

  @override
  Future<OcrResult> build() {
    final imagePaths = ref.watch(capturedImageProvider);
    return _ocrService.extractTextFromImages(imagePaths);
  }
}
