import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../platform/file_bridge.dart';
import '../services/conversation_json_service.dart';
import '../services/settings_service.dart';
import '../services/storage_archive_service.dart';
import '../services/storage_service.dart';
import '../services/storage_transfer_coordinator.dart';
import '../widgets/ai_memory_card.dart';
import '../widgets/alpha_icons.dart';
import '../widgets/animated_nav_icons.dart';
import '../widgets/animated_storage_icons.dart';
import '../widgets/attachment_preview.dart';
import '../widgets/personal_profile_card.dart';

/// Unified Storage hub managing global Images, Files, Chats JSON data,
/// platform storage quotas, and full `.alpha.zip` backup/restore archives.
class StorageScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onClose;
  final VoidCallback? onDataChanged;
  final int initialTabIndex;
  final bool? isWebOverride;
  final StorageService? storageService;
  final StorageArchiveService? archiveService;
  final SettingsService? settingsService;
  final ConversationJsonService? jsonService;

  const StorageScreen({
    super.key,
    this.embedded = false,
    this.onClose,
    this.onDataChanged,
    this.initialTabIndex = 0,
    this.isWebOverride,
    this.storageService,
    this.archiveService,
    this.settingsService,
    this.jsonService,
  });

  @override
  State<StorageScreen> createState() => _StorageScreenState();
}

class _StorageScreenState extends State<StorageScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final SettingsService _settings;
  late final StorageService _storage;
  late final StorageArchiveService _archive;
  late final ConversationJsonService _json;

  StorageSnapshot? _snapshot;
  late final ValueNotifier<int> _quotaNotifier;
  final _transfer = StorageTransferCoordinator.instance;
  int _activeTabIndex = 0;
  bool _exportAskEveryTime = false;
  String? _exportCustomDir;
  bool _loading = true;
  bool _busy = false;
  String? _errorText;

  bool get _isWeb => widget.isWebOverride ?? kIsWeb;
  bool get _isVi => Localizations.localeOf(context).languageCode == 'vi';

  @override
  void initState() {
    super.initState();
    _activeTabIndex = widget.initialTabIndex.clamp(0, 2);
    _tabController = TabController(
      length: 3,
      initialIndex: _activeTabIndex,
      vsync: this,
    )..addListener(_onTabChanged);
    _settings = widget.settingsService ?? SettingsService();
    _storage =
        widget.storageService ?? StorageService(settingsService: _settings);
    _archive =
        widget.archiveService ??
        StorageArchiveService(
          settingsService: _settings,
          storageService: _storage,
          jsonService: widget.jsonService,
        );
    _json = widget.jsonService ?? ConversationJsonService();
    _quotaNotifier = ValueNotifier<int>(
      StorageConstants.defaultQuotaGb(isWebOverride: _isWeb),
    );
    _transfer.dataRevision.addListener(_onBackgroundImportDone);
    _loadExportPrefs();
    _reload();
  }

  void _onBackgroundImportDone() {
    if (!mounted) return;
    _reload();
  }

  Future<void> _loadExportPrefs() async {
    final ask = await _settings.getExportAskEveryTime();
    final dir = await _settings.getExportCustomDir();
    if (!mounted) return;
    setState(() {
      _exportAskEveryTime = ask;
      _exportCustomDir = dir;
    });
  }

  Future<void> _pickExportFolder() async {
    final uri = await FilePicker.pickDirectory(
      dialogTitle: _isVi
          ? 'Chọn thư mục tự động lưu bản sao lưu'
          : 'Select default backup folder',
    );
    if (uri == null || !mounted) return;
    final path = uri.scheme == 'file' ? uri.toFilePath() : uri.toString();
    if (path.isEmpty) return;
    await _settings.saveExportCustomDir(path);
    await _settings.saveExportAskEveryTime(false);
    if (!mounted) return;
    setState(() {
      _exportCustomDir = path;
      _exportAskEveryTime = false;
    });
  }

  Future<void> _toggleExportAskEveryTime(bool ask) async {
    await _settings.saveExportAskEveryTime(ask);
    if (!mounted) return;
    setState(() => _exportAskEveryTime = ask);
  }

  String _shortDirName(String path) {
    final parts = path.split(RegExp(r'[/\\]+')).where((s) => s.isNotEmpty).toList();
    if (parts.isEmpty) return path;
    return parts.last;
  }

  void _onTabChanged() {
    if (!mounted) return;
    if (_tabController.index != _activeTabIndex) {
      setState(() => _activeTabIndex = _tabController.index);
    }
  }

  @override
  void dispose() {
    _transfer.dataRevision.removeListener(_onBackgroundImportDone);
    _tabController.removeListener(_onTabChanged);
    _quotaNotifier.dispose();
    _tabController.dispose();
    super.dispose();
  }

  int _reloadSeq = 0;

  Future<void> _reload() async {
    if (!mounted) return;
    final seq = ++_reloadSeq;
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      final snapshot = await _storage.loadSnapshot(isWebOverride: _isWeb);
      if (!mounted || seq != _reloadSeq) return;
      setState(() {
        _snapshot = snapshot;
        _quotaNotifier.value = snapshot.quotaGb;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _reloadSeq) return;
      setState(() {
        _errorText = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _saveQuotaGb(int gb) async {
    final prevQuota = _quotaNotifier.value;
    final clamped = StorageConstants.clampQuotaGb(gb, isWebOverride: _isWeb);
    _quotaNotifier.value = clamped;
    final prevSnapshot = _snapshot;
    if (prevSnapshot != null && prevSnapshot.quotaGb != clamped) {
      // Update snapshot quota in-place without setting _loading = true so
      // dragging the slider never flashes or rebuilds the whole screen.
      _snapshot = StorageSnapshot(
        images: prevSnapshot.images,
        files: prevSnapshot.files,
        imagesTotalBytes: prevSnapshot.imagesTotalBytes,
        filesTotalBytes: prevSnapshot.filesTotalBytes,
        conversationsCount: prevSnapshot.conversationsCount,
        conversationsEstimatedBytes: prevSnapshot.conversationsEstimatedBytes,
        totalUsedBytes: prevSnapshot.totalUsedBytes,
        quotaGb: clamped,
        quotaBytes: clamped * StorageConstants.bytesPerGb,
        isWeb: prevSnapshot.isWeb,
      );
    }
    try {
      await _settings.saveStorageQuotaGb(clamped, isWebOverride: _isWeb);
    } catch (e) {
      if (!mounted) return;
      _quotaNotifier.value = prevQuota;
      _snapshot = prevSnapshot;
      _showSnack(
        _isVi ? 'Không thể lưu hạn mức: $e' : 'Failed to save quota: $e',
        isError: true,
      );
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    final colors = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? colors.error : null,
      ),
    );
  }

  void _exportAlphaZip() {
    _transfer.startExport(
      archiveService: _archive,
      settingsService: _settings,
      isWeb: _isWeb,
      isVi: _isVi,
    );
  }

  void _importAlphaZip() {
    _transfer.startImport(
      archiveService: _archive,
      isWeb: _isWeb,
      isVi: _isVi,
      onDataChanged: widget.onDataChanged,
    );
  }

  Future<void> _exportChatsJson() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final jsonStr = await _json.exportAllJson(includeArchived: true);
      final ts = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
      final saved = await _json.saveExportFile(
        jsonContent: jsonStr,
        fileName: 'alpha_conversations_$ts.json',
        dialogTitle: _isVi
            ? 'Xuất toàn bộ trò chuyện (JSON)'
            : 'Export all conversations (JSON)',
      );
      if (saved != null) {
        _showSnack(
          _isVi ? 'Đã xuất tệp JSON thành công.' : 'Exported JSON successfully.',
        );
      }
    } catch (e) {
      _showSnack(
        _isVi ? 'Xuất JSON thất bại: $e' : 'Export JSON failed: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importChatsJson() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await _json.pickAndImportJsonFile();
      if (result == null) return;
      await _reload();
      widget.onDataChanged?.call();
      _showSnack(
        _isVi
            ? 'Đã nhập ${result.importedCount} cuộc trò chuyện.'
            : 'Imported ${result.importedCount} conversations.',
      );
    } catch (e) {
      _showSnack(
        _isVi ? 'Nhập JSON thất bại: $e' : 'Import JSON failed: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _downloadAttachment(StorageAttachmentEntry entry) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await FileBridge.readBytes(
        entry.attachment.path,
        inlineBase64: entry.attachment.inlineData,
      );
      if (bytes == null || bytes.isEmpty) {
        _showSnack(
          _isVi
              ? 'Không tìm thấy nội dung tệp để tải xuống.'
              : 'File bytes are unavailable to download.',
          isError: true,
        );
        return;
      }
      await FilePicker.saveFile(
        fileName: entry.attachment.name,
        bytes: bytes,
        mimeType: entry.attachment.mimeType ?? 'application/octet-stream',
        dialogTitle: _isVi ? 'Lưu tệp' : 'Save file',
      );
    } catch (e) {
      _showSnack(
        _isVi ? 'Không thể tải tệp: $e' : 'Unable to save file: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDeleteAttachment(StorageAttachmentEntry entry) async {
    final colors = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_isVi ? 'Xóa tệp đính kèm?' : 'Delete attachment?'),
        content: Text(
          _isVi
              ? 'Xóa "${entry.attachment.name}" (${StorageService.formatBytes(entry.bytesSize)}) khỏi bộ nhớ và gỡ liên kết ở ${entry.referenceCount} vị trí?'
              : 'Remove "${entry.attachment.name}" (${StorageService.formatBytes(entry.bytesSize)}) from storage and unlink ${entry.referenceCount} reference(s)?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(_isVi ? 'Hủy' : 'Cancel'),
          ),
          FilledButton(
            key: const ValueKey('storage-confirm-delete-btn'),
            style: FilledButton.styleFrom(backgroundColor: colors.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(_isVi ? 'Xóa' : 'Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await _storage.deleteAttachment(entry);
      await _reload();
      widget.onDataChanged?.call();
      _showSnack(
        _isVi ? 'Đã xóa "${entry.attachment.name}".' : 'Deleted "${entry.attachment.name}".',
      );
    } catch (e) {
      _showSnack(
        _isVi ? 'Xóa tệp thất bại: $e' : 'Delete failed: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDeleteAllConversations() async {
    final colors = Theme.of(context).colorScheme;
    final count = _snapshot?.conversationsCount ?? 0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          _isVi ? 'Xóa toàn bộ trò chuyện?' : 'Delete all conversations?',
        ),
        content: Text(
          _isVi
              ? 'Hành động này sẽ xóa vĩnh viễn $count cuộc trò chuyện cùng toàn bộ ảnh và tệp đính kèm trong bộ nhớ cục bộ. Bạn nên xuất .alpha.zip trước khi tiếp tục.'
              : 'This permanently deletes $count conversations along with all locally stored images and files. Export a .alpha.zip backup first if needed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(_isVi ? 'Hủy' : 'Cancel'),
          ),
          FilledButton(
            key: const ValueKey('storage-confirm-delete-all-btn'),
            style: FilledButton.styleFrom(backgroundColor: colors.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(_isVi ? 'Xóa tất cả' : 'Delete all'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await _storage.deleteAllConversationsAndAttachments();
      await _reload();
      widget.onDataChanged?.call();
      _showSnack(
        _isVi
            ? 'Đã xóa toàn bộ trò chuyện và tệp lưu trữ.'
            : 'Deleted all conversations and stored attachments.',
      );
    } catch (e) {
      _showSnack(
        _isVi ? 'Xóa dữ liệu thất bại: $e' : 'Failed to clear data: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openImagePreview(StorageAttachmentEntry entry) async {
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: SizedBox(
          width: MediaQuery.sizeOf(dialogContext).width * 0.9,
          height: MediaQuery.sizeOf(dialogContext).height * 0.82,
          child: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 5,
                  child: Center(
                    child: FileBridge.buildImage(
                      path: entry.attachment.path,
                      inlineBase64: entry.attachment.inlineData,
                      fit: BoxFit.contain,
                      cacheWidth: 1600,
                      errorBuilder: (_, _, _) => const AlphaIcon(
                        AlphaIcons.brokenImage,
                        color: Colors.white70,
                        size: 56,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                left: 12,
                right: 52,
                child: Text(
                  '${entry.attachment.name} • ${StorageService.formatBytes(entry.bytesSize)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: IconButton.filledTonal(
                  tooltip: _isVi ? 'Đóng' : 'Close',
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  icon: const AlphaIcon(AlphaIcons.close),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleClose() {
    if (widget.onClose != null) {
      widget.onClose!();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      key: widget.embedded ? const ValueKey('embedded-storage-pane') : null,
      appBar: AppBar(
        leading: IconButton(
          key: widget.embedded
              ? const ValueKey('embedded-storage-back-btn')
              : const ValueKey('storage-back-btn'),
          tooltip: _isVi ? 'Quay lại' : 'Back',
          icon: const AlphaIcon(AlphaIcons.back),
          onPressed: _handleClose,
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AnimatedStorageGlyph(active: true, size: 20),
            const SizedBox(width: 8),
            Text(_isVi ? 'Lưu trữ' : 'Storage'),
          ],
        ),
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          AnimatedRefreshButton(
            key: const ValueKey('storage-refresh-btn'),
            tooltip: _isVi ? 'Làm mới' : 'Refresh',
            spinning: _loading || _busy,
            onPressed: _busy ? null : _reload,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_busy)
            const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _errorText != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AlphaIcon(
                            AlphaIcons.warning,
                            size: 36,
                            color: colors.error,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _errorText!,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _reload,
                            child: Text(_isVi ? 'Thử lại' : 'Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : NestedScrollView(
                    headerSliverBuilder: (context, _) => [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 960),
                              child: _buildQuotaCard(context, _snapshot!),
                            ),
                          ),
                        ),
                      ),
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _PinnedTabBarDelegate(
                          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                          borderColor: colors.outlineVariant,
                          tabBar: TabBar(
                            controller: _tabController,
                            tabs: [
                              Tab(
                                key: const ValueKey('storage-tab-images'),
                                icon: AnimatedStorageTabIcon(
                                  kind: StorageTabKind.images,
                                  active: _activeTabIndex == 0,
                                ),
                                text: _isVi ? 'Ảnh' : 'Images',
                              ),
                              Tab(
                                key: const ValueKey('storage-tab-files'),
                                icon: AnimatedStorageTabIcon(
                                  kind: StorageTabKind.files,
                                  active: _activeTabIndex == 1,
                                ),
                                text: _isVi ? 'Thư mục' : 'Files',
                              ),
                              Tab(
                                key: const ValueKey('storage-tab-chats'),
                                icon: AnimatedStorageTabIcon(
                                  kind: StorageTabKind.chats,
                                  active: _activeTabIndex == 2,
                                ),
                                text: _isVi ? 'Trò chuyện' : 'Chats',
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    body: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildImagesTab(context, _snapshot!),
                        _buildFilesTab(context, _snapshot!),
                        _buildChatsTab(context, _snapshot!),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuotaCard(BuildContext context, StorageSnapshot snapshot) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final minGb = StorageConstants.minQuotaGb(isWebOverride: _isWeb);
    final maxGb = StorageConstants.maxQuotaGb(isWebOverride: _isWeb);

    return ValueListenableBuilder<int>(
      valueListenable: _quotaNotifier,
      builder: (context, quotaGb, _) {
        final effectiveQuotaGb = quotaGb.clamp(minGb, maxGb);
        final effectiveQuotaBytes = effectiveQuotaGb * StorageConstants.bytesPerGb;
        final rawRatio = effectiveQuotaBytes <= 0
            ? 0.0
            : (snapshot.totalUsedBytes / effectiveQuotaBytes);
        final ratio = rawRatio.clamp(0.0, 1.0);
        // Under 10% free space remaining (>= 90% used) triggers warning red.
        final isCritical = effectiveQuotaBytes > 0 && rawRatio >= 0.90;
        final isNear =
            effectiveQuotaBytes > 0 &&
            rawRatio >= StorageConstants.warningThresholdRatio;
        final progressColor = isCritical
            ? colors.error
            : isNear
            ? const Color(0xFFD97706)
            : colors.primary;

        return Card(
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: isNear
                  ? progressColor.withValues(alpha: 0.55)
                  : colors.outlineVariant,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedStorageGlyph(
                          active: true,
                          size: 20,
                          color: progressColor,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${StorageService.formatBytes(snapshot.totalUsedBytes)} / $effectiveQuotaGb GB',
                          key: const ValueKey('storage-quota-label'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isNear
                            ? progressColor.withValues(alpha: 0.14)
                            : colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _isWeb
                            ? 'Web: $minGb–$maxGb GB'
                            : (_isVi
                                  ? 'Hạn mức: $minGb–$maxGb GB'
                                  : 'Limit: $minGb–$maxGb GB'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: isNear
                              ? progressColor
                              : colors.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          key: const ValueKey('storage-quota-bar'),
                          value: ratio,
                          minHeight: 7,
                          backgroundColor: colors.surfaceContainerHighest,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            progressColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 48,
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 220),
                        style: (theme.textTheme.labelMedium ?? const TextStyle())
                            .copyWith(
                              fontWeight: FontWeight.w700,
                              color: (isCritical || isNear)
                                  ? progressColor
                                  : colors.onSurface,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                        child: Text(
                          '${(ratio * 100).round()}%',
                          key: const ValueKey('storage-quota-percent'),
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Slider(
                        key: const ValueKey('storage-quota-slider'),
                        value: effectiveQuotaGb.toDouble(),
                        min: minGb.toDouble(),
                        max: maxGb.toDouble(),
                        divisions: maxGb - minGb,
                        label: '$effectiveQuotaGb GB',
                        onChanged: _busy
                            ? null
                            : (v) => _quotaNotifier.value = v.round(),
                        onChangeEnd: _busy
                            ? null
                            : (v) => _saveQuotaGb(v.round()),
                      ),
                    ),
                    Text(
                      '$effectiveQuotaGb GB',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                if (_isWeb) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        AlphaIcon(
                          AlphaIcons.info,
                          size: 15,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _isVi
                                ? 'Trên Web, trình duyệt tự giới hạn dung lượng lưu trữ cục bộ (IndexedDB/RAM).'
                                : 'On Web, browser storage limits (IndexedDB/RAM) apply automatically.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ValueListenableBuilder<StorageTransferState>(
                      valueListenable: _transfer.exportState,
                      builder: (_, state, _) => _MorphingTransferButton(
                        key: const ValueKey('storage-export-archive-btn'),
                        state: state,
                        idleLabel: _isVi
                            ? 'Xuất .alpha.zip'
                            : 'Export .alpha.zip',
                        idleIcon: AlphaIcons.fileDownload,
                        filled: true,
                        onPressed: _exportAlphaZip,
                      ),
                    ),
                    ValueListenableBuilder<StorageTransferState>(
                      valueListenable: _transfer.importState,
                      builder: (_, state, _) => _MorphingTransferButton(
                        key: const ValueKey('storage-import-archive-btn'),
                        state: state,
                        idleLabel: _isVi
                            ? 'Nhập .alpha.zip'
                            : 'Import .alpha.zip',
                        idleIcon: AlphaIcons.fileUpload,
                        filled: false,
                        onPressed: _importAlphaZip,
                      ),
                    ),
                  ],
                ),
                if (!_isWeb) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      AlphaIcon(
                        AlphaIcons.fileDownload,
                        size: 14,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _exportAskEveryTime
                              ? (_isVi
                                    ? 'Lưu: Hỏi mỗi lần'
                                    : 'Save: Ask each time')
                              : (_exportCustomDir != null
                                    ? (_isVi
                                          ? 'Tự lưu: ${_shortDirName(_exportCustomDir!)}'
                                          : 'Auto: ${_shortDirName(_exportCustomDir!)}')
                                    : (_isVi
                                          ? 'Tự lưu: Downloads'
                                          : 'Auto: Downloads')),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('storage-export-folder-btn'),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: _pickExportFolder,
                        child: Text(
                          _isVi ? 'Chọn đích' : 'Folder',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      FilterChip(
                        key: const ValueKey('storage-export-ask-chip'),
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          _isVi ? 'Hỏi' : 'Ask',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        selected: _exportAskEveryTime,
                        onSelected: _toggleExportAskEveryTime,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildImagesTab(BuildContext context, StorageSnapshot snapshot) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (snapshot.images.isEmpty) {
      return _emptyTab(
        context,
        icon: AlphaIcons.image,
        title: _isVi ? 'Chưa có ảnh nào' : 'No images saved',
        subtitle: _isVi
            ? 'Ảnh đính kèm trong các cuộc trò chuyện sẽ xuất hiện ở đây.'
            : 'Images attached in conversations will appear here.',
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Text(
                  _isVi
                      ? '${snapshot.images.length} ảnh • ${StorageService.formatBytes(snapshot.imagesTotalBytes)}'
                      : '${snapshot.images.length} image(s) • ${StorageService.formatBytes(snapshot.imagesTotalBytes)}',
                  key: const ValueKey('storage-images-summary'),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 200,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.86,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final entry = snapshot.images[index];
                    return Card(
                      key: ValueKey('storage-img-card-${entry.key}'),
                      elevation: 0,
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: colors.outlineVariant),
                      ),
                      child: InkWell(
                        onTap: () => _openImagePreview(entry),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: Container(
                                color: colors.surfaceContainerHighest,
                                child: FileBridge.buildImage(
                                  path: entry.attachment.path,
                                  inlineBase64: entry.attachment.inlineData,
                                  fit: BoxFit.cover,
                                  cacheWidth: 320,
                                  errorBuilder: (_, _, _) => Center(
                                    child: AlphaIcon(
                                      AlphaIcons.brokenImage,
                                      color: colors.onSurfaceVariant,
                                      size: 28,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(8, 6, 4, 6),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          entry.attachment.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                        Text(
                                          StorageService.formatBytes(
                                            entry.bytesSize,
                                          ),
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: colors.onSurfaceVariant,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    key: ValueKey(
                                      'storage-delete-img-${entry.attachment.id}',
                                    ),
                                    tooltip: _isVi ? 'Xóa' : 'Delete',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: _busy
                                        ? null
                                        : () => _confirmDeleteAttachment(entry),
                                    icon: AlphaIcon(
                                      AlphaIcons.delete,
                                      size: 17,
                                      color: colors.error,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  childCount: snapshot.images.length,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilesTab(BuildContext context, StorageSnapshot snapshot) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (snapshot.files.isEmpty) {
      return _emptyTab(
        context,
        icon: AlphaIcons.file,
        title: _isVi ? 'Chưa có tệp nào' : 'No files saved',
        subtitle: _isVi
            ? 'Tài liệu và tệp đính kèm trong trò chuyện sẽ hiển thị tại đây.'
            : 'Documents and attached files from chats will appear here.',
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          itemCount: snapshot.files.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _isVi
                      ? '${snapshot.files.length} tệp • ${StorageService.formatBytes(snapshot.filesTotalBytes)}'
                      : '${snapshot.files.length} file(s) • ${StorageService.formatBytes(snapshot.filesTotalBytes)}',
                  key: const ValueKey('storage-files-summary'),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              );
            }
            final entry = snapshot.files[index - 1];
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                elevation: 0,
                margin: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: colors.outlineVariant),
                ),
                child: ListTile(
                  leading: AlphaIcon(
                    AttachmentUiUtils.iconForName(entry.attachment.name),
                    size: 24,
                    color: colors.primary,
                  ),
                  title: Text(
                    entry.attachment.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${StorageService.formatBytes(entry.bytesSize)} • ${entry.primaryConversationTitle}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: _isVi ? 'Tải xuống' : 'Download',
                        onPressed: _busy
                            ? null
                            : () => _downloadAttachment(entry),
                        icon: const AlphaIcon(AlphaIcons.download, size: 18),
                      ),
                      IconButton(
                        key: ValueKey(
                          'storage-delete-file-${entry.attachment.id}',
                        ),
                        tooltip: _isVi ? 'Xóa' : 'Delete',
                        onPressed: _busy
                            ? null
                            : () => _confirmDeleteAttachment(entry),
                        icon: AlphaIcon(
                          AlphaIcons.delete,
                          size: 18,
                          color: colors.error,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildChatsTab(BuildContext context, StorageSnapshot snapshot) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: colors.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isVi ? 'Dữ liệu trò chuyện' : 'Conversation data',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _metricTile(
                            context,
                            label: _isVi ? 'Cuộc trò chuyện' : 'Conversations',
                            value: '${snapshot.conversationsCount}',
                            valueKey: const ValueKey('storage-chats-count'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _metricTile(
                            context,
                            label: _isVi ? 'Dung lượng ước tính' : 'Estimated size',
                            value: StorageService.formatBytes(
                              snapshot.conversationsEstimatedBytes,
                            ),
                            valueKey: const ValueKey('storage-chats-size'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          key: const ValueKey('storage-export-json-btn'),
                          onPressed: _busy ? null : _exportChatsJson,
                          icon: const AlphaIcon(
                            AlphaIcons.fileDownload,
                            size: 17,
                          ),
                          label: Text(_isVi ? 'Xuất JSON' : 'Export JSON'),
                        ),
                        OutlinedButton.icon(
                          key: const ValueKey('storage-import-json-btn'),
                          onPressed: _busy ? null : _importChatsJson,
                          icon: const AlphaIcon(
                            AlphaIcons.fileUpload,
                            size: 17,
                          ),
                          label: Text(_isVi ? 'Nhập JSON' : 'Import JSON'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            PersonalProfileCard(
              onSettingsChanged: widget.onDataChanged,
            ),
            const SizedBox(height: 12),
            AiMemoryCard(
              onChanged: widget.onDataChanged,
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: colors.error.withValues(alpha: 0.45)),
              ),
              child: ListTile(
                leading: AlphaIcon(
                  AlphaIcons.deleteSweep,
                  color: colors.error,
                ),
                title: Text(
                  _isVi
                      ? 'Xóa toàn bộ cuộc trò chuyện'
                      : 'Delete all conversations',
                  style: TextStyle(
                    color: colors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  _isVi
                      ? 'Xóa lịch sử, ảnh và tệp cục bộ.'
                      : 'Delete chats, images, and local files.',
                ),
                trailing: TextButton(
                  key: const ValueKey('storage-delete-all-chats-btn'),
                  style: TextButton.styleFrom(foregroundColor: colors.error),
                  onPressed: (_busy || snapshot.conversationsCount == 0)
                      ? null
                      : _confirmDeleteAllConversations,
                  child: Text(_isVi ? 'Xóa' : 'Delete'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricTile(
    BuildContext context, {
    required String label,
    required String value,
    Key? valueKey,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            key: valueKey,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyTab(
    BuildContext context, {
    required AlphaGlyph icon,
    required String title,
    required String subtitle,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AlphaIcon(icon, size: 38, color: colors.onSurfaceVariant),
            const SizedBox(height: 10),
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PinnedTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  final Color backgroundColor;
  final Color borderColor;

  _PinnedTabBarDelegate({
    required this.tabBar,
    required this.backgroundColor,
    required this.borderColor,
  });

  @override
  double get minExtent => tabBar.preferredSize.height + 1;

  @override
  double get maxExtent => tabBar.preferredSize.height + 1;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedTabBarDelegate oldDelegate) {
    return tabBar != oldDelegate.tabBar ||
        backgroundColor != oldDelegate.backgroundColor ||
        borderColor != oldDelegate.borderColor;
  }
}

/// Action button that morphs directly into a live horizontal progress bar
/// while a background export/import runs, turns green on completion, and red
/// on failure before gracefully returning to its idle button state.
class _MorphingTransferButton extends StatelessWidget {
  final StorageTransferState state;
  final String idleLabel;
  final AlphaGlyph idleIcon;
  final bool filled;
  final VoidCallback onPressed;

  const _MorphingTransferButton({
    super.key,
    required this.state,
    required this.idleLabel,
    required this.idleIcon,
    required this.filled,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = disableAnim
        ? Duration.zero
        : const Duration(milliseconds: 220);

    final isRunning = state.isRunning;
    final isDone = state.isDone;
    final isError = state.hasError;

    final trackColor = isError
        ? colors.error.withValues(alpha: 0.14)
        : isDone
        ? const Color(0xFF10B981).withValues(alpha: 0.16)
        : filled
        ? colors.primary.withValues(alpha: isRunning ? 0.16 : 1.0)
        : colors.surface;

    final fillColor = isError
        ? colors.error
        : isDone
        ? const Color(0xFF10B981)
        : colors.primary;

    final borderColor = isError
        ? colors.error
        : isDone
        ? const Color(0xFF10B981)
        : filled
        ? colors.primary
        : colors.outlineVariant;

    final label = state.label ?? idleLabel;
    final activeIcon = isError
        ? AlphaIcons.warning
        : isDone
        ? AlphaIcons.check
        : idleIcon;
    final pct = (state.progress * 100).round();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final contentColor = (isRunning || isDone || isError)
        ? (isError
              ? colors.error
              : isDone
              ? (isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46))
              : colors.onSurface)
        : (filled ? colors.onPrimary : colors.onSurface);

    return AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      height: 40,
      constraints: BoxConstraints(
        minWidth: isRunning ? 196 : 148,
      ),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor,
          width: (isRunning || isDone || isError) ? 1.2 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: isRunning ? null : onPressed,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (isRunning || isDone || isError)
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TweenAnimationBuilder<double>(
                      duration: disableAnim
                          ? Duration.zero
                          : const Duration(milliseconds: 360),
                      curve: Curves.easeOutCubic,
                      tween: Tween<double>(
                        begin: 0.0,
                        end: state.progress.clamp(0.0, 1.0),
                      ),
                      builder: (_, value, _) => FractionallySizedBox(
                        widthFactor: value,
                        heightFactor: 1.0,
                        child: ColoredBox(
                          color: fillColor.withValues(
                            alpha: isRunning ? 0.28 : 0.22,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isRunning)
                      SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colors.primary,
                        ),
                      )
                    else
                      AlphaIcon(activeIcon, size: 17, color: contentColor),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        isRunning ? '$label $pct%' : label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: contentColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
