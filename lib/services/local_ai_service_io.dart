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
  Future<void> _opChain = Future<void>.value();

  bool _isReady = false;
  bool _swapping = false;
  bool _disposeRequested = false;
  String? _initializationError;
  String? _activeModelPath;
  String _activeModelName = LocalAiConstants.modelName;
  bool _isUsingCustomModel = false;
  int _activeGenerations = 0;
  Completer<void>? _generationsIdle;

  bool get isReady => _isReady && !_swapping && !_disposeRequested;
  String? get initializationError => _initializationError;
  String? get activeModelPath => _activeModelPath;
  String get activeModelName => _activeModelName;
  bool get isUsingCustomModel => _isUsingCustomModel;

  Future<T> _runSerialized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _opChain = _opChain.then((_) async {
      try {
        completer.complete(await action());
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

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
      if (await f.exists()) return await f.length();
    }
    try {
      final pathToCheck = await _defaultModelPath();
      final f = File(pathToCheck);
      if (await f.exists()) return await f.length();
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

    final temporaryFile = File('$modelPath.part');
    final sink = temporaryFile.openWrite(mode: FileMode.writeOnly);
    try {
      // Write in 1 MB chunks to avoid allocating an extra full-size copy.
      const chunkBytes = 1024 * 1024;
      var offset = 0;
      final total = byteData.lengthInBytes;
      while (offset < total) {
        final end = (offset + chunkBytes) < total
            ? offset + chunkBytes
            : total;
        sink.add(
          byteData.buffer.asUint8List(
            byteData.offsetInBytes + offset,
            end - offset,
          ),
        );
        offset = end;
      }
      await sink.flush();
      await sink.close();

      final copiedLength = await temporaryFile.length();
      if (copiedLength != total || copiedLength == 0) {
        throw StateError('File model được sao chép không đầy đủ.');
      }

      if (await modelFile.exists()) {
        await modelFile.delete();
      }
      await temporaryFile.rename(modelPath);
    } catch (_) {
      try {
        await sink.close();
      } catch (_) {}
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
    if (_isReady && !_swapping) return Future<void>.value();
    return _initializationFuture ??= _runSerialized(_initialize);
  }

  Future<void> _initialize() async {
    LlamaEngine? engine;
    try {
      if (_disposeRequested) return;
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

  static bool get isDesktopModelManagementSupported =>
      !kIsWeb &&
      (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  /// Exports the currently active `.gguf` model via streamed file copy.
  /// Supported strictly on Windows, Linux, and macOS (never mobile/Web).
  Future<String> exportActiveModelTo(String destinationPath) {
    if (!isDesktopModelManagementSupported) {
      return Future<String>.error(
        UnsupportedError(
          'Xuất/nhập tệp .gguf chỉ hỗ trợ trên Windows, Linux và macOS.',
        ),
      );
    }
    return _runSerialized(() async {
      await _waitForIdle();
      final sourcePath = (_activeModelPath != null &&
              await File(_activeModelPath!).exists())
          ? _activeModelPath!
          : await _ensureBundledModelExtracted();
      await copyFileStreamed(sourcePath, destinationPath);
      return destinationPath;
    });
  }

  Future<void> _waitForIdle() async {
    while (_activeGenerations > 0) {
      _generationsIdle ??= Completer<void>();
      await _generationsIdle!.future;
    }
  }

  /// Validates, copies via stream, backs up any existing custom model, and
  /// hot-swaps a custom `.gguf` model. Restores the previously working custom
  /// model (or falls back to bundled `Alpha AI`) if loading fails.
  Future<void> importCustomModel(
    String sourcePath, {
    String? displayName,
  }) {
    if (!isDesktopModelManagementSupported) {
      return Future<void>.error(
        UnsupportedError(
          'Xuất/nhập tệp .gguf chỉ hỗ trợ trên Windows, Linux và macOS.',
        ),
      );
    }
    return _runSerialized(() async {
      if (_disposeRequested) {
        throw StateError('LocalAiService đã được dispose.');
      }
      if (!await validateGgufHeader(sourcePath)) {
        throw const FormatException(
          'Tệp không hợp lệ. Vui lòng chọn model đúng định dạng .gguf.',
        );
      }

      _swapping = true;
      await _waitForIdle();

      final directory = await getApplicationSupportDirectory();
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }
      final targetPath = p.join(directory.path, customModelFileName);
      final partPath = '$targetPath.part';
      final backupPath = '$targetPath.bak';
      final srcLength = await File(sourcePath).length();
      final prevName = _activeModelName;
      final prevCustom = _isUsingCustomModel;
      final prevPath = _activeModelPath;
      LlamaEngine? nextEngine;
      var movedOldToBackup = false;

      try {
        final copied = await copyFileStreamed(sourcePath, partPath);
        if (copied != srcLength || copied < 16) {
          throw StateError('Sao chép file model bị thiếu dữ liệu.');
        }

        // Validate candidate model load on `partPath` BEFORE touching the
        // working file, then dispose `nextEngine` before renaming on Windows
        // so the OS never raises ERROR_SHARING_VIOLATION on an open mmap handle.
        LlamaEngine? probeEngine = LlamaEngine(LlamaBackend());
        try {
          await probeEngine.setModel(LlamaModel(ModelSource.path(partPath)));
        } finally {
          await probeEngine.dispose();
          probeEngine = null;
        }

        if (_disposeRequested) {
          throw StateError('LocalAiService đã được dispose.');
        }

        final oldEngine = _engine;
        _engine = null;
        _isReady = false;
        if (oldEngine != null) {
          await oldEngine.dispose();
        }

        final targetFile = File(targetPath);
        final backupFile = File(backupPath);
        if (await backupFile.exists()) await backupFile.delete();
        if (await targetFile.exists()) {
          await targetFile.rename(backupPath);
          movedOldToBackup = true;
        }
        await File(partPath).rename(targetPath);

        nextEngine = LlamaEngine(LlamaBackend());
        await nextEngine.setModel(LlamaModel(ModelSource.path(targetPath)));

        if (_disposeRequested) {
          await nextEngine.dispose();
          nextEngine = null;
          throw StateError('LocalAiService đã được dispose.');
        }

        final resolvedName =
            (displayName != null && displayName.trim().isNotEmpty)
            ? displayName.trim()
            : p.basename(sourcePath);

        await _settings.saveCustomLocalModelPath(targetPath);
        await _settings.saveCustomLocalModelName(resolvedName);

        // Clean up backup after the new model is committed.
        if (movedOldToBackup && await backupFile.exists()) {
          try {
            await backupFile.delete();
          } catch (_) {}
        }

        _engine = nextEngine;
        nextEngine = null;
        _activeModelPath = targetPath;
        _activeModelName = resolvedName;
        _isUsingCustomModel = true;
        _isReady = true;
        _initializationError = null;
      } catch (error) {
        if (nextEngine != null) {
          try {
            await nextEngine.dispose();
          } catch (_) {}
        }
        final partFile = File(partPath);
        if (await partFile.exists()) {
          try {
            await partFile.delete();
          } catch (_) {}
        }
        // Restore previous custom model if we had already rotated it aside.
        if (movedOldToBackup) {
          final backupFile = File(backupPath);
          if (await backupFile.exists()) {
            try {
              final targetFile = File(targetPath);
              if (await targetFile.exists()) await targetFile.delete();
              await backupFile.rename(targetPath);
            } catch (_) {}
          }
        }
        if (_engine == null && !_disposeRequested) {
          if (prevCustom && prevPath != null && await File(prevPath).exists()) {
            try {
              final restoreEngine = LlamaEngine(LlamaBackend());
              await restoreEngine.setModel(
                LlamaModel(ModelSource.path(prevPath)),
              );
              _engine = restoreEngine;
              _activeModelPath = prevPath;
              _activeModelName = prevName;
              _isUsingCustomModel = true;
              _isReady = true;
            } catch (_) {
              await _initialize();
            }
          } else {
            await _settings.saveCustomLocalModelPath(null);
            await _settings.saveCustomLocalModelName(null);
            _isUsingCustomModel = false;
            _activeModelName = LocalAiConstants.modelName;
            _activeModelPath = null;
            await _initialize();
          }
        }
        throw StateError(
          'Không nạp được model tùy chỉnh — giữ nguyên/khôi phục model an toàn ($error).',
        );
      } finally {
        _swapping = false;
      }
    });
  }

  /// Removes any custom `.gguf` model and reloads bundled `Alpha AI`.
  Future<void> resetToDefaultModel() {
    return _runSerialized(() async {
      if (_disposeRequested) return;
      _swapping = true;
      try {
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
        await _initialize();
      } finally {
        _swapping = false;
      }
    });
  }

  /// Non-streaming helper used by local orchestration. Rethrows errors instead
  /// of returning fake error text so callers can fall back cleanly.
  Future<String> generateResponse(
    String prompt, {
    double temperature = 0.0,
    Duration? timeout,
  }) async {
    final buffer = StringBuffer();
    final deadline = timeout == null ? null : (Stopwatch()..start());
    final iterator = StreamIterator<String>(
      generateResponseStream(prompt, temperature: temperature),
    );
    try {
      while (true) {
        final Duration? remaining;
        if (timeout == null || deadline == null) {
          remaining = null;
        } else {
          remaining = timeout - deadline.elapsed;
          if (remaining <= Duration.zero) {
            throw TimeoutException(
              'Local AI response exceeded ${timeout.inMilliseconds}ms.',
              timeout,
            );
          }
        }
        final hasNext = remaining == null
            ? await iterator.moveNext()
            : await iterator.moveNext().timeout(remaining);
        if (!hasNext) break;
        buffer.write(iterator.current);
      }
      return buffer.toString();
    } finally {
      await iterator.cancel();
    }
  }

  /// Streams decoded model output serialized against swaps and concurrent sessions.
  Stream<String> generateResponseStream(
    String prompt, {
    double temperature = 0.0,
  }) async* {
    if (_disposeRequested || _swapping || !_isReady || _engine == null) {
      throw StateError('AI Local chưa sẵn sàng.');
    }
    if (prompt.trim().isEmpty) return;

    // Wait for any in-progress local generation so a single LlamaEngine is
    // never driven concurrently by overlapping ChatSessions.
    while (_activeGenerations > 0) {
      if (_disposeRequested || _swapping) {
        throw StateError('AI Local đang bận đổi model.');
      }
      _generationsIdle ??= Completer<void>();
      await _generationsIdle!.future;
    }

    final engine = _engine;
    if (_disposeRequested || _swapping || !_isReady || engine == null) {
      throw StateError('AI Local chưa sẵn sàng.');
    }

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
    _swapping = true;

    final initialization = _initializationFuture;
    if (initialization != null) {
      try {
        await initialization;
      } catch (_) {}
    }

    await _runSerialized(() async {
      await _waitForIdle();
      final engine = _engine;
      _engine = null;
      _isReady = false;
      if (engine != null) {
        await engine.dispose();
      }
    });
  }
}
