import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:llamadart/llamadart.dart';

class LocalAiService {
  LlamaEngine? _engine;
  bool _isReady = false;
  bool _isInitializing = false; // Chốt chặn

  bool get isReady => _isReady;

  Future<void> initModelFromAssets() async {
    // Nếu đang load hoặc đã load xong thì bỏ qua, không làm gì cả
    if (_isInitializing || _isReady) return;
    _isInitializing = true;

    try {
      final dir = await getApplicationSupportDirectory();
      final modelPath = '${dir.path}/Qwen3-0.6B-Q8_0.gguf';
      final file = File(modelPath);

      if (!await file.exists()) {
        print(
            'Đang copy model từ assets ra bộ nhớ (lần đầu có thể mất vài giây)...');
        final byteData =
            await rootBundle.load('assets/models/Qwen3-0.6B-Q8_0.gguf');

        await file.writeAsBytes(
          byteData.buffer
              .asUint8List(byteData.offsetInBytes, byteData.lengthInBytes),
          flush: true,
        );
        print('Copy model thành công!');
      }

      print('Đang load model vào RAM...');
      _engine = LlamaEngine(LlamaBackend());
      await _engine!.loadModel(modelPath);
      _isReady = true;
      print('Model Qwen3-0.6B đã sẵn sàng!');
    } catch (e) {
      print('Lỗi khởi tạo AI Local: $e');
      _isReady = false;
    } finally {
      _isInitializing = false;
    }
  }

  Future<String> generateResponse(String prompt,
      {double temperature = 0.0}) async {
    if (_engine == null || !_isReady) return 'AI Local chưa sẵn sàng.';

    final session = ChatSession(_engine!);
    final buffer = StringBuffer();

    try {
      await for (final chunk in session.create([LlamaTextContent(prompt)])) {
        final text = chunk.choices.first.delta.content;
        if (text != null) buffer.write(text);
      }
    } catch (e) {
      return 'Lỗi AI Local: $e';
    }

    return buffer.toString();
  }

  void dispose() {
    _engine?.dispose();
    _isReady = false;
  }
}
