import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:llamadart/llamadart.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/constants.dart';
import 'settings_service.dart';

class LocalAiService {
  static const List<int> ggufMagicBytes = [0x47, 0x47, 0x55, 0x46]; // 'GGUF'
  static const String customModelFileName = 'custom_alpha_model.gguf';

  final SettingsService _settings = SettingsService();

  LlamaEngine? _engine;
  Future<void>? _initializationFuture;

  bool _isReady = false;
  bool _disposeRequested = false;
  String? _initializationError;
  String? _activeModelPath;
  String _activeModelName = LocalAiConstants.modelName;
  bool _isUsingCustomModel = false;
  int _activeGenerations = 0;
  Completer<void>? _generationsIdle;

  bool get isReady => _isReady;
  String? get initializationError => _initializationError;
  String? get activeModelPath => _activeModelPath;
  String get activeModelName => _activeModelName;
  bool get isUsingCustomModel => _isUsingCustomModel;

  /// Validates `.gguf` extension and the 4-byte `GGUF` magic header without
  /// loading the full file into memory.
  static Future<bool> validateGgufHeader(String filePath) async {
    if (!filePath.toLowerCase().endsWith('.gguf')) return false;
    final file = File(filePath);
    if (!await file.exists()) return false;
    final length = await file.length();
    if (length < 16) return false;

    final raf = await file.open(mode: FileMode.read);
    try {
      final header = await raf.read(4);
      if (header.length != 4) return false;
      for (var i = 0; i < 4; i++) {
        if (header[i] != ggufMagicBytes[i]) return false;
      }
      return true;
    } finally {
      await raf.close();
    }
  }

  /// Copies a potentially large model file via buffered streams (no OOM).
  static Future<int> copyFileStreamed(
    String sourcePath,
    String destinationPath,
  ) async {
    final src = File(sourcePath);
    if (!await src.exists()) {
      throw FileSystemException('Source model file not found.', sourcePath);
    }
    final dst = File(destinationPath);
    if (!await dst.parent.exists()) {
      await dst.parent.create(recursive: true);
    }

    final sink = dst.openWrite(mode: FileMode.writeOnly);
    try {
      await sink.addStream(src.openRead());
      await sink.flush();
    } finally {
      await sink.close();
    }
    return dst.length();
  }

  Future<int?> getActiveModelSizeBytes() async {
    final path = _activeModelPath;
    if (path != null && path.isNotEmpty) {
      final f = File(path);
      if (await f.exists()) return f.length();
    }
    try {
      final pathToCheck = await _defaultModelPath();
      final f = File(pathToCheck);
      if (await f.exists()) return f.length();
    } catch (_) {}
    return null;
  }

  Future<String> _defaultModelPath() async {
    final directory = await getApplicationSupportDirectory();
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return p.join(directory.path, LocalAiConstants.modelFileName);
  }

  Future<String> _ensureBundledModelExtracted() async {
    final modelPath = await _defaultModelPath();
    final modelFile = File(modelPath);
    if (await modelFile.exists() && await modelFile.length() > 0) {
      return modelPath;
    }

    ByteData byteData;
    try {
      debugPrint('Đang copy model từ assets...');
      byteData = await rootBundle.load(LocalAiConstants.modelAssetPath);
    } on FlutterError {
      throw StateError(
        'Chưa có file model cục bộ (${LocalAiConstants.modelFileName}).',
      );
    }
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
          // Keep original copy error.
        }
      }
      rethrow;
    }
    return modelPath;
  }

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
      final customPath = await _settings.getCustomLocalModelPath();
      final customName = await _settings.getCustomLocalModelName();

      String modelPath;
      bool usingCustom = false;
      String modelName = LocalAiConstants.modelName;

      if (customPath != null &&
          customPath.isNotEmpty &&
          await validateGgufHeader(customPath)) {
        modelPath = customPath;
        usingCustom = true;
        modelName = (customName != null && customName.trim().isNotEmpty)
            ? customName.trim()
            : p.basename(customPath);
      } else {
        if (customPath != null && customPath.isNotEmpty) {
          await _settings.saveCustomLocalModelPath(null);
          await _settings.saveCustomLocalModelName(null);
        }
        try {
          modelPath = await _ensureBundledModelExtracted();
        } on StateError catch (e) {
          _initializationError = e.message;
          _isReady = false;
          return;
        }
      }

      if (!await File(modelPath).exists() ||
          await File(modelPath).length() == 0) {
        throw StateError('File model không hợp lệ hoặc rỗng.');
      }

      debugPrint('Đang load model vào RAM...');
      engine = LlamaEngine(LlamaBackend());
      await engine.setModel(LlamaModel(ModelSource.path(modelPath)));

      if (_disposeRequested) {
        final loadedEngine = engine;
        engine = null;
        await loadedEngine.dispose();
        return;
      }

      _engine = engine;
      _activeModelPath = modelPath;
      _activeModelName = modelName;
      _isUsingCustomModel = usingCustom;
      _isReady = true;
      _initializationError = null;
      engine = null;
      debugPrint('Model $_activeModelName đã sẵn sàng.');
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

  /// Exports the currently active `.gguf` model via streamed file copy.
  Future<String> exportActiveModelTo(String destinationPath) async {
    final sourcePath = (_activeModelPath != null &&
            await File(_activeModelPath!).exists())
        ? _activeModelPath!
        : await _ensureBundledModelExtracted();
    await copyFileStreamed(sourcePath, destinationPath);
    return destinationPath;
  }

  Future<void> _waitForIdle() async {
    if (_activeGenerations > 0) {
      _generationsIdle ??= Completer<void>();
      await _generationsIdle!.future;
    }
  }

  /// Validates, atomically copies via stream, and hot-swaps a custom `.gguf`
  /// model. Automatically rolls back to bundled `Alpha AI` on any load error.
  Future<void> importCustomModel(
    String sourcePath, {
    String? displayName,
  }) async {
    if (!await validateGgufHeader(sourcePath)) {
      throw const FormatException(
        'Tệp không hợp lệ. Vui lòng chọn model đúng định dạng .gguf.',
      );
    }

    await _waitForIdle();

    final directory = await getApplicationSupportDirectory();
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    final targetPath = p.join(directory.path, customModelFileName);
    final partPath = '$targetPath.part';
    final srcLength = await File(sourcePath).length();

    try {
      final copied = await copyFileStreamed(sourcePath, partPath);
      if (copied != srcLength || copied < 16) {
        throw StateError('Sao chép file model bị thiếu dữ liệu.');
      }

      final oldEngine = _engine;
      _engine = null;
      _isReady = false;
      if (oldEngine != null) {
        await oldEngine.dispose();
      }

      final targetFile = File(targetPath);
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await File(partPath).rename(targetPath);

      final nextEngine = LlamaEngine(LlamaBackend());
      await nextEngine.setModel(LlamaModel(ModelSource.path(targetPath)));

      final resolvedName = (displayName != null && displayName.trim().isNotEmpty)
          ? displayName.trim()
          : p.basename(sourcePath);

      await _settings.saveCustomLocalModelPath(targetPath);
      await _settings.saveCustomLocalModelName(resolvedName);

      _engine = nextEngine;
      _activeModelPath = targetPath;
      _activeModelName = resolvedName;
      _isUsingCustomModel = true;
      _isReady = true;
      _initializationError = null;
    } catch (error) {
      // Clean up temporary/broken custom file and automatically roll back.
      for (final pPath in [partPath, targetPath]) {
        final f = File(pPath);
        if (await f.exists()) {
          try {
            await f.delete();
          } on FileSystemException {
            // Best-effort cleanup.
          }
        }
      }
      await _settings.saveCustomLocalModelPath(null);
      await _settings.saveCustomLocalModelName(null);
      _isUsingCustomModel = false;
      _activeModelName = LocalAiConstants.modelName;
      _activeModelPath = null;
      _initializationFuture = null;
      await initModelFromAssets();
      throw StateError(
        'Không nạp được model tùy chỉnh — đã tự động khôi phục Alpha AI mặc định ($error).',
      );
    }
  }

  /// Removes any custom `.gguf` model and reloads bundled `Alpha AI`.
  Future<void> resetToDefaultModel() async {
    await _waitForIdle();
    final oldEngine = _engine;
    _engine = null;
    _isReady = false;
    if (oldEngine != null) {
      await oldEngine.dispose();
    }

    try {
      final directory = await getApplicationSupportDirectory();
      final customFile = File(p.join(directory.path, customModelFileName));
      if (await customFile.exists()) {
        await customFile.delete();
      }
    } catch (_) {}

    await _settings.saveCustomLocalModelPath(null);
    await _settings.saveCustomLocalModelName(null);
    _isUsingCustomModel = false;
    _activeModelName = LocalAiConstants.modelName;
    _activeModelPath = null;
    _initializationFuture = null;
    await initModelFromAssets();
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

    await _waitForIdle();

    final engine = _engine;
    _engine = null;
    _isReady = false;
    if (engine != null) {
      await engine.dispose();
    }
  }
}
