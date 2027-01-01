import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/constants.dart';
import '../platform/export_destination.dart';
import 'attachment/utils/archive_utils.dart';
import 'settings_service.dart';
import 'storage_archive_service.dart';
import 'storage_service.dart';

enum StorageTransferPhase { idle, running, done, error }

@immutable
class StorageTransferState {
  final StorageTransferPhase phase;
  final double progress;
  final String? label;
  final bool isError;

  const StorageTransferState({
    this.phase = StorageTransferPhase.idle,
    this.progress = 0.0,
    this.label,
    this.isError = false,
  });

  bool get isRunning => phase == StorageTransferPhase.running;
  bool get isDone => phase == StorageTransferPhase.done;
  bool get hasError => phase == StorageTransferPhase.error;
}

/// App-lifetime singleton that executes `.alpha.zip` exports and imports in the
/// background so navigating away from [StorageScreen] never cancels them.
///
/// - **Export:** auto-saves to Downloads (or user's custom destination) unless
///   `exportAskEveryTime` is enabled in preferences.
/// - **Import:** always prompts the user to pick the `.alpha.zip` file first.
class StorageTransferCoordinator {
  StorageTransferCoordinator._();

  static final StorageTransferCoordinator instance =
      StorageTransferCoordinator._();

  final ValueNotifier<StorageTransferState> exportState =
      ValueNotifier<StorageTransferState>(const StorageTransferState());
  final ValueNotifier<StorageTransferState> importState =
      ValueNotifier<StorageTransferState>(const StorageTransferState());

  /// Bumped whenever a background import completes so open UIs refresh data.
  final ValueNotifier<int> dataRevision = ValueNotifier<int>(0);

  Timer? _exportResetTimer;
  Timer? _importResetTimer;

  void _scheduleReset(ValueNotifier<StorageTransferState> target, {required bool isExport}) {
    final prev = isExport ? _exportResetTimer : _importResetTimer;
    prev?.cancel();
    final timer = Timer(const Duration(milliseconds: 3200), () {
      if (target.value.phase != StorageTransferPhase.running) {
        target.value = const StorageTransferState();
      }
    });
    if (isExport) {
      _exportResetTimer = timer;
    } else {
      _importResetTimer = timer;
    }
  }

  /// Starts exporting `.alpha.zip` in the background. Safe to leave StorageScreen.
  Future<void> startExport({
    required StorageArchiveService archiveService,
    required SettingsService settingsService,
    required bool isWeb,
    required bool isVi,
  }) async {
    if (exportState.value.isRunning) return;
    _exportResetTimer?.cancel();
    exportState.value = StorageTransferState(
      phase: StorageTransferPhase.running,
      progress: 0.14,
      label: isVi ? 'Đang đóng gói...' : 'Packing...',
    );

    try {
      final result = await archiveService.exportAlphaZipBytes(
        isWebOverride: isWeb,
      );
      exportState.value = StorageTransferState(
        phase: StorageTransferPhase.running,
        progress: 0.72,
        label: isVi ? 'Đang lưu...' : 'Saving...',
      );

      final ts = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;
      final fileName = 'alpha_backup_$ts${StorageConstants.archiveExtension}';
      final askEveryTime = await settingsService.getExportAskEveryTime();
      final customDir = await settingsService.getExportCustomDir();

      String? savedLocation;
      if (!isWeb && !askEveryTime) {
        savedLocation = await saveBytesToExportFolder(
          bytes: result.bytes,
          fileName: fileName,
          customDir: customDir,
        );
      }
      if (savedLocation == null) {
        final uri = await archiveService.saveAlphaZipFile(
          bytes: result.bytes,
          fileName: fileName,
          dialogTitle: isVi
              ? 'Xuất gói sao lưu .alpha.zip'
              : 'Export .alpha.zip backup',
        );
        if (uri == null) {
          // User cancelled save dialog cleanly.
          exportState.value = const StorageTransferState();
          return;
        }
        savedLocation = uri.toString();
      }

      exportState.value = StorageTransferState(
        phase: StorageTransferPhase.done,
        progress: 1.0,
        label: isVi
            ? 'Đã lưu (${StorageService.formatBytes(result.bytes.length)})'
            : 'Saved (${StorageService.formatBytes(result.bytes.length)})',
      );
      _scheduleReset(exportState, isExport: true);
    } catch (e) {
      exportState.value = StorageTransferState(
        phase: StorageTransferPhase.error,
        progress: 1.0,
        isError: true,
        label: isVi ? 'Xuất lỗi' : 'Export failed',
      );
      _scheduleReset(exportState, isExport: true);
    }
  }

  /// Prompts the user to pick a `.alpha.zip` file, then imports in the background.
  Future<void> startImport({
    required StorageArchiveService archiveService,
    required bool isWeb,
    required bool isVi,
    VoidCallback? onDataChanged,
  }) async {
    if (importState.value.isRunning) return;
    _importResetTimer?.cancel();
    importState.value = StorageTransferState(
      phase: StorageTransferPhase.running,
      progress: 0.20,
      label: isVi ? 'Chọn tệp...' : 'Select file...',
    );

    try {
      importState.value = StorageTransferState(
        phase: StorageTransferPhase.running,
        progress: 0.45,
        label: isVi ? 'Đang giải nén...' : 'Importing...',
      );
      final result = await archiveService.pickAndImportAlphaZip(
        isWebOverride: isWeb,
      );
      if (result == null) {
        importState.value = const StorageTransferState();
        return;
      }
      importState.value = StorageTransferState(
        phase: StorageTransferPhase.done,
        progress: 1.0,
        label: isVi
            ? 'Đã nhập ${result.importedConversations} chat'
            : 'Imported ${result.importedConversations} chats',
      );
      dataRevision.value++;
      onDataChanged?.call();
      _scheduleReset(importState, isExport: false);
    } on ArchiveExtractionException {
      importState.value = StorageTransferState(
        phase: StorageTransferPhase.error,
        progress: 1.0,
        isError: true,
        label: isVi ? 'Tệp không hợp lệ' : 'Invalid archive',
      );
      _scheduleReset(importState, isExport: false);
    } catch (_) {
      importState.value = StorageTransferState(
        phase: StorageTransferPhase.error,
        progress: 1.0,
        isError: true,
        label: isVi ? 'Nhập lỗi' : 'Import failed',
      );
      _scheduleReset(importState, isExport: false);
    }
  }
}
