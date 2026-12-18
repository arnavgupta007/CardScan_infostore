import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// One recognized line and the image from which ML Kit extracted it.
class OcrLine {
  const OcrLine({
    required this.text,
    required this.top,
    required this.left,
    required this.width,
    required this.height,
    required this.imageIndex,
    required this.imagePath,
  });

  final String text;
  final double top;
  final double left;
  final double width;
  final double height;

  /// Zero is the front image; one is the optional back image.
  final int imageIndex;

  /// Original path lets later steps relate OCR lines to the captured image.
  final String imagePath;
}

/// Combined plain text and per-line geometry from one or more card images.
class OcrResult {
  const OcrResult({required this.fullText, required this.lines});

  final String fullText;
  final List<OcrLine> lines;
}

/// Runs on-device Latin-script text recognition using Google ML Kit.
class OcrService {
  /// Extracts text and line geometry from a single image.
  Future<OcrResult> extractText(String imagePath) {
    return extractTextFromImages([imagePath]);
  }

  /// Extracts text from the front image and optional back image in order.
  Future<OcrResult> extractTextFromImages(List<String> imagePaths) async {
    if (imagePaths.isEmpty) {
      return const OcrResult(fullText: '', lines: []);
    }

    final recognizer = TextRecognizer(
      script: TextRecognitionScript.latin,
    );

    try {
      final textParts = <String>[];
      final lines = <OcrLine>[];

      for (var imageIndex = 0; imageIndex < imagePaths.length; imageIndex++) {
        final imagePath = imagePaths[imageIndex];
        final inputImage = InputImage.fromFilePath(imagePath);
        final recognizedText = await recognizer.processImage(inputImage);

        if (recognizedText.text.trim().isNotEmpty) {
          textParts.add(recognizedText.text);
        }

        for (final block in recognizedText.blocks) {
          for (final line in block.lines) {
            final box = line.boundingBox;
            lines.add(
              OcrLine(
                text: line.text,
                top: box.top,
                left: box.left,
                width: box.width,
                height: box.height,
                imageIndex: imageIndex,
                imagePath: imagePath,
              ),
            );
          }
        }
      }

      return OcrResult(
        fullText: textParts.join('\n'),
        lines: List<OcrLine>.unmodifiable(lines),
      );
    } finally {
      await recognizer.close();
    }
  }
}
