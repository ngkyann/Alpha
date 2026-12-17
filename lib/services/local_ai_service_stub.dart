import 'dart:async';

/// Web / non-IO stub for LocalAiService where native GGUF inference is unavailable.
class LocalAiService {
  bool get isReady => false;
  String? get initializationError => 'Local AI is not available on Web.';

  Future<void> initModelFromAssets() async {}

  Future<String> generateResponse(
    String prompt, {
    double temperature = 0.0,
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
