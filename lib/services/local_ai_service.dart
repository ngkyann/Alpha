import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:llamadart/llamadart.dart';

import '../core/constants.dart';

class LocalAiService {
  LlamaEngine? _engine;

  Future<void>? _initializationFuture;

  bool _isReady = false;
  String? _initializationError;

  bool get isReady => _isReady;
  String? get initializationError => _initializationError;

  Future<void> initModelFromAssets() {
    if (_isReady) return Future.value();

    // Các nơi gọi đồng thời sẽ chờ cùng một lần khởi tạo.
    return _initializationFuture ??= _initialize();
  }

  Future<void> _initialize() async {
    LlamaEngine? engine;

    try {
      final dir = await getApplicationSupportDirectory();
      final modelPath = '${dir.path}/${LocalAiConstants.modelFileName}';
      final file = File(modelPath);

      if (!await file.exists() || await file.length() == 0) {
        debugPrint('Đang copy model từ assets...');

        final byteData = await rootBundle.load(LocalAiConstants.modelAssetPath);

        await file.writeAsBytes(
          byteData.buffer.asUint8List(
            byteData.offsetInBytes,
            byteData.lengthInBytes,
          ),
          flush: true,
        );
      }

      if (await file.length() == 0) {
        throw Exception('File model không hợp lệ hoặc rỗng.');
      }

      debugPrint('Đang load model vào RAM...');

      engine = LlamaEngine(LlamaBackend());
      await engine.loadModel(modelPath);

      _engine = engine;
      _isReady = true;
      _initializationError = null;

      debugPrint('Model ${LocalAiConstants.modelName} đã sẵn sàng.');
    } catch (e, stackTrace) {
      debugPrint('Lỗi khởi tạo AI Local: $e');
      debugPrintStack(stackTrace: stackTrace);

      _initializationError = e.toString();
      _isReady = false;

      engine?.dispose();
      _engine = null;
    } finally {
      _initializationFuture = null;
    }
  }

  Future<String> generateResponse(
    String prompt, {
    double temperature = 0.0,
  }) async {
    final engine = _engine;

    if (!_isReady || engine == null) {
      return 'AI Local chưa sẵn sàng.';
    }

    if (prompt.trim().isEmpty) return '';

    final session = ChatSession(engine);
    final buffer = StringBuffer();

    try {
      await for (final chunk in session.create(
        [LlamaTextContent(prompt)],
        params: GenerationParams(temp: temperature.clamp(0.0, 2.0).toDouble()),
      )) {
        if (chunk.choices.isEmpty) continue;

        final text = chunk.choices.first.delta.content;
        if (text != null) buffer.write(text);
      }

      return buffer.toString();
    } catch (e, stackTrace) {
      debugPrint('Lỗi AI Local: $e');
      debugPrintStack(stackTrace: stackTrace);

      return 'Lỗi AI Local: $e';
    }
  }

  Future<void> dispose() async {
    final engine = _engine;

    _engine = null;
    _isReady = false;

    if (engine != null) {
      await engine.dispose();
    }
  }
}
