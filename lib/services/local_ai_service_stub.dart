import 'dart:async';

import '../core/constants.dart';

/// Web / non-IO stub for LocalAiService where native GGUF inference is unavailable.
class LocalAiService {
  static const List<int> ggufMagicBytes = [0x47, 0x47, 0x55, 0x46];

  static bool get isDesktopModelManagementSupported => false;

  bool get isReady => false;
  String? get initializationError => 'Local AI is not available on Web.';
  String? get activeModelPath => null;
  String get activeModelName => LocalAiConstants.modelName;
  bool get isUsingCustomModel => false;

  static Future<bool> validateGgufHeader(String filePath) async => false;

  static Future<int> copyFileStreamed(
    String sourcePath,
    String destinationPath,
  ) async {
    throw UnsupportedError('Local AI is not available on Web.');
  }

  Future<int?> getActiveModelSizeBytes() async => null;

  Future<void> initModelFromAssets() async {}

  Future<String> exportActiveModelTo(String destinationPath) async {
    throw UnsupportedError('Local AI is not available on Web.');
  }

  Future<void> importCustomModel(
    String sourcePath, {
    String? displayName,
  }) async {
    throw UnsupportedError('Local AI is not available on Web.');
  }

  Future<void> resetToDefaultModel() async {}

  Future<String> generateResponse(
    String prompt, {
    double temperature = 0.0,
    Duration? timeout,
  }) async {
    throw UnsupportedError('Local AI is not available on Web.');
  }

  Stream<String> generateResponseStream(
    String prompt, {
    double temperature = 0.0,
  }) {
    return Stream<String>.error(
      UnsupportedError('Local AI is not available on Web.'),
    );
  }

  Future<void> dispose() async {}
}
