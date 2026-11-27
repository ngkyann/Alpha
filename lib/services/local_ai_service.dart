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
  bool _disposeRequested = false;
  String? _initializationError;
  int _activeGenerations = 0;
  Completer<void>? _generationsIdle;

  bool get isReady => _isReady;
  String? get initializationError => _initializationError;

  Future<void> initModelFromAssets() {
    if (_disposeRequested) {
      return Future<void>.error(StateError('LocalAiService đã được dispose.'));
    }
    if (_isReady) return Future<void>.value();
    return _initializationFuture ??= _initialize();
  }

  Future<void> _initialize() async {
    LlamaEngine? engine;
    try {
      final directory = await getApplicationSupportDirectory();
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }

      final modelPath = '${directory.path}/${LocalAiConstants.modelFileName}';
      final modelFile = File(modelPath);

      if (!await modelFile.exists() || await modelFile.length() == 0) {
        debugPrint('Đang copy model từ assets...');
        final byteData = await rootBundle.load(LocalAiConstants.modelAssetPath);
        final modelBytes = byteData.buffer.asUint8List(
          byteData.offsetInBytes,
          byteData.lengthInBytes,
        );

        final temporaryFile = File('$modelPath.part');
        try {
          if (await temporaryFile.exists()) {
            await temporaryFile.delete();
          }
          await temporaryFile.writeAsBytes(modelBytes, flush: true);
          final copiedLength = await temporaryFile.length();
          if (copiedLength != byteData.lengthInBytes || copiedLength == 0) {
            throw StateError('File model được sao chép không đầy đủ.');
          }

          if (await modelFile.exists()) {
            await modelFile.delete();
          }
          await temporaryFile.rename(modelPath);
        } catch (_) {
          if (await temporaryFile.exists()) {
            try {
              await temporaryFile.delete();
            } on FileSystemException {
              // Keep the original copy error.
            }
          }
          rethrow;
        }
      }

      if (!await modelFile.exists() || await modelFile.length() == 0) {
        throw StateError('File model không hợp lệ hoặc rỗng.');
      }

      debugPrint('Đang load model vào RAM...');
      engine = LlamaEngine(LlamaBackend());
      await engine.setModel(LlamaModel(ModelSource.path(modelPath)));

      // dispose() may have been called while the native model was loading.
      if (_disposeRequested) {
        final loadedEngine = engine;
        engine = null;
        await loadedEngine.dispose();
        return;
      }

      _engine = engine;
      _isReady = true;
      _initializationError = null;
      engine = null; // Ownership moved to this service.
      debugPrint('Model ${LocalAiConstants.modelName} đã sẵn sàng.');
    } catch (error, stackTrace) {
      debugPrint('Lỗi khởi tạo AI Local: $error');
      debugPrintStack(stackTrace: stackTrace);
      _initializationError = error.toString();
      _isReady = false;
      _engine = null;
    } finally {
      try {
        if (engine != null) {
          await engine.dispose();
        }
      } finally {
        _initializationFuture = null;
      }
    }
  }

  /// Compatibility helper for non-streaming callers such as ATL tagging.
  Future<String> generateResponse(
    String prompt, {
    double temperature = 0.0,
  }) async {
    final buffer = StringBuffer();
    try {
      await for (final chunk in generateResponseStream(
        prompt,
        temperature: temperature,
      )) {
        buffer.write(chunk);
      }
      return buffer.toString();
    } catch (error, stackTrace) {
      debugPrint('Lỗi AI Local: $error');
      debugPrintStack(stackTrace: stackTrace);
      return 'Lỗi AI Local: $error';
    }
  }

  /// Streams decoded model output so the chat UI can display local responses
  /// incrementally and cancel generation through normal stream cancellation.
  Stream<String> generateResponseStream(
    String prompt, {
    double temperature = 0.0,
  }) async* {
    final engine = _engine;
    if (_disposeRequested || !_isReady || engine == null) {
      throw StateError('AI Local chưa sẵn sàng.');
    }
    if (prompt.trim().isEmpty) return;

    _activeGenerations++;
    try {
      final session = ChatSession(engine);
      await for (final chunk in session.create(
        [LlamaTextContent(prompt)],
        params: GenerationParams(temp: temperature.clamp(0.0, 2.0).toDouble()),
      )) {
        if (chunk.choices.isEmpty) continue;
        final text = chunk.choices.first.delta.content;
        if (text != null && text.isNotEmpty) yield text;
      }
    } finally {
      _activeGenerations--;
      if (_activeGenerations == 0) {
        _generationsIdle?.complete();
        _generationsIdle = null;
      }
    }
  }

  Future<void> dispose() async {
    if (_disposeRequested) return;
    _disposeRequested = true;

    final initialization = _initializationFuture;
    if (initialization != null) {
      await initialization;
    }

    if (_activeGenerations > 0) {
      _generationsIdle ??= Completer<void>();
      await _generationsIdle!.future;
    }

    final engine = _engine;
    _engine = null;
    _isReady = false;
    if (engine != null) {
      await engine.dispose();
    }
  }
}
