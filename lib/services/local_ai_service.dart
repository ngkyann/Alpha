import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:llamadart/llamadart.dart';

class LocalAiService {
  LlamaEngine? _engine;
  bool _isReady = false;

  bool get isReady => _isReady;

  Future<void> initModelFromAssets() async {
    try {
      final dir = await getApplicationSupportDirectory();
      final modelPath = '${dir.path}/qwen1.5b.gguf';
      final file = File(modelPath);

      if (!await file.exists()) {
        final byteData = await rootBundle.load('assets/models/qwen1.5b.gguf');
        await file.writeAsBytes(
          byteData.buffer
              .asUint8List(byteData.offsetInBytes, byteData.lengthInBytes),
        );
      }

      print('Đang load model...');
      _engine = LlamaEngine(LlamaBackend()); // Khởi tạo theo cách mới
      await _engine!.loadModel(modelPath);
      _isReady = true;
      print('Model đã sẵn sàng!');
    } catch (e) {
      print('Lỗi khởi tạo AI Local: $e');
      _isReady = false;
    }
  }

  Future<String> generateResponse(String prompt) async {
    if (_engine == null || !_isReady) return 'AI Local chưa sẵn sàng.';

    // Cú pháp đúng: Khởi tạo ChatSession và gọi create
    final session = ChatSession(_engine!);
    final buffer = StringBuffer();

    try {
      // session.create nhận vào một List các LlamaTextContent
      await for (final chunk in session.create([LlamaTextContent(prompt)])) {
        // Lấy nội dung text từ chunk trả về
        final text = chunk.choices.first.delta.content;
        if (text != null) {
          buffer.write(text);
        }
      }
    } catch (e) {
      return 'Lỗi khi AI Local phản hồi: $e';
    }

    return buffer.toString();
  }

  void dispose() {
    _engine?.dispose();
    _isReady = false;
  }
}
