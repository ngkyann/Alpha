import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_version.dart';
import '../core/theme_manager.dart';
import '../services/atl_service.dart';
import '../services/settings_service.dart';
import '../services/keyboard_shortcuts_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _controller = TextEditingController();
  final _service = SettingsService();
  final _atlService = AtlService();
  final ThemeManager _themeManager = ThemeManager();

  bool _obscure = true;
  bool _editingApiKey = false;
  bool _apiKeyChanged = false;
  bool _loading = true;
  String? _atlVersion;
  bool _isUpdatingAtl = false;
  Map<String, String> _shortcuts = {};

  @override
  void initState() {
    super.initState();
    _load();
    _loadAtlVersion();
  }

  Future<void> _load() async {
    final values = await Future.wait([
      _service.getApiKey(),
      _service.getKeyboardShortcuts(),
    ]);
    if (!mounted) return;
    _controller.text = values[0] as String? ?? '';
    setState(() {
      _shortcuts = values[1] as Map<String, String>;
      _loading = false;
    });
  }

  Future<void> _loadAtlVersion() async {
    final atl = await _atlService.getLocalAtl();
    if (mounted)
      setState(() => _atlVersion = atl['version'] ?? 'Chưa có (chưa từng tải)');
  }

  Future<void> _manualUpdateAtl() async {
    if (_isUpdatingAtl) return;
    setState(() => _isUpdatingAtl = true);
    try {
      final hasUpdate = await _atlService.checkAndDownload(
        onStatus: (status) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(status),
              duration: const Duration(seconds: 1),
            ),
          );
        },
      );
      if (!mounted) return;
      await _loadAtlVersion();
      if (!mounted) return;
      if (!hasUpdate)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không có bản cập nhật mới.')),
        );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Cập nhật ATL thất bại: $e')));
    } finally {
      if (mounted) setState(() => _isUpdatingAtl = false);
    }
  }

  Future<void> _saveApiKey() async {
    await _service.saveApiKey(_controller.text.trim());
    if (!mounted) return;
    setState(() {
      _editingApiKey = false;
      _apiKeyChanged = true;
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Đã lưu API Key.')));
  }

  Future<void> _selectTheme(AppThemeMode mode) => _themeManager.setTheme(mode);

  String _themeName(AppThemeMode mode) => switch (mode) {
    AppThemeMode.light => 'Light Mode',
    AppThemeMode.dark => 'Dark Mode',
    AppThemeMode.gray => 'Gray Mode',
  };

  IconData _themeIcon(AppThemeMode mode) => switch (mode) {
    AppThemeMode.light => Icons.light_mode_rounded,
    AppThemeMode.dark => Icons.dark_mode_rounded,
    AppThemeMode.gray => Icons.contrast_rounded,
  };

  Future<void> _editShortcut(ShortcutDefinition definition) async {
    if (!definition.editable) return;
    final value = await showDialog<String>(
      context: context,
      builder: (_) => _ShortcutCaptureDialog(title: definition.label),
    );
    if (value == null || !mounted) return;
    if (!KeyboardShortcutsService.isValidCombination(value)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Chỉ hỗ trợ một phím hoặc một tổ hợp gồm phím bổ trợ + một phím.',
          ),
        ),
      );
      return;
    }
    final duplicate = _shortcuts.entries.any(
      (entry) =>
          entry.key != definition.id &&
          entry.value.toLowerCase() == value.toLowerCase(),
    );
    if (duplicate) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tổ hợp phím này đã được sử dụng.')),
      );
      return;
    }
    final updated = Map<String, String>.from(_shortcuts)
      ..[definition.id] = value;
    await _service.saveKeyboardShortcuts(updated);
    if (mounted)
      setState(() {
        _shortcuts = updated;
        _apiKeyChanged =
            true; // Báo ChatScreen nạp lại cấu hình khi thoát Settings.
      });
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
  );

  Widget _surface({required Widget child}) =>
      Card(margin: EdgeInsets.zero, child: child);

  Widget _buildAppearance(AppThemeMode mode) {
    return _surface(
      child: PopupMenuButton<AppThemeMode>(
        tooltip: 'Thay đổi giao diện',
        onSelected: _selectTheme,
        itemBuilder: (_) => AppThemeMode.values
            .map(
              (item) => PopupMenuItem(
                value: item,
                child: Row(
                  children: [
                    Icon(_themeIcon(item), size: 20),
                    const SizedBox(width: 12),
                    Text(_themeName(item)),
                    if (item == mode) ...[
                      const Spacer(),
                      const Icon(Icons.check, size: 18),
                    ],
                  ],
                ),
              ),
            )
            .toList(),
        child: ListTile(
          leading: CircleAvatar(child: Icon(_themeIcon(mode))),
          title: const Text('Theme'),
          subtitle: Text(_themeName(mode)),
          trailing: const Icon(Icons.expand_more_rounded),
        ),
      ),
    );
  }

  Widget _buildApiKey() {
    return _surface(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              readOnly: !_editingApiKey,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: 'Gemini API Key',
                hintText: 'Chưa thiết lập API Key',
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Hiện API Key' : 'Ẩn API Key',
                  icon: Icon(
                    _obscure ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: _editingApiKey
                    ? _saveApiKey
                    : () => setState(() => _editingApiKey = true),
                icon: Icon(
                  _editingApiKey ? Icons.save_outlined : Icons.edit_outlined,
                ),
                label: Text(_editingApiKey ? 'Save' : 'Edit API Key'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSystemInfo() {
    return _surface(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.rule_outlined),
            title: const Text('Phiên bản ATL'),
            subtitle: Text(_atlVersion ?? 'Đang tải...'),
            trailing: _isUpdatingAtl
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : IconButton(
                    tooltip: 'Cập nhật ATL',
                    onPressed: _manualUpdateAtl,
                    icon: const Icon(Icons.download_rounded),
                  ),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Alpha'),
            subtitle: const Text('Ứng dụng trợ lý AI'),
          ),
          ListTile(
            leading: const Icon(Icons.tag),
            title: const Text('Phiên bản ứng dụng'),
            subtitle: Text(AppVersion.display),
          ),
        ],
      ),
    );
  }

  Widget _buildShortcuts() {
    final definitions = KeyboardShortcutsService.definitions;
    final scheme = Theme.of(context).colorScheme;
    return _surface(
      child: Table(
        columnWidths: const {
          0: FlexColumnWidth(3),
          1: FlexColumnWidth(2),
          2: FixedColumnWidth(52),
        },
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(
            decoration: BoxDecoration(color: scheme.surfaceContainerHighest),
            children: const [
              Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Chức năng',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Phím tắt',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              SizedBox(),
            ],
          ),
          for (final item in definitions)
            TableRow(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  child: Text(item.label),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: scheme.primary.withValues(alpha: .25),
                        ),
                      ),
                      child: Text(
                        _shortcuts[item.id] ?? item.defaultKey,
                        style: TextStyle(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: item.editable
                      ? 'Chỉnh sửa phím tắt'
                      : 'Phím tắt cố định',
                  onPressed: item.editable ? () => _editShortcut(item) : null,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) Navigator.of(context).pop(_apiKeyChanged);
      },
      child: ValueListenableBuilder<AppThemeMode>(
        valueListenable: _themeManager.themeMode,
        builder: (context, mode, _) => Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _sectionTitle('Appearance'),
                    _buildAppearance(mode),
                    const SizedBox(height: 22),
                    _sectionTitle('Gemini API Key'),
                    _buildApiKey(),
                    const SizedBox(height: 22),
                    _sectionTitle('Thông tin hệ thống'),
                    _buildSystemInfo(),
                    const SizedBox(height: 22),
                    _sectionTitle('Keyboard Shortcuts'),
                    _buildShortcuts(),
                  ],
                ),
        ),
      ),
    );
  }
}

class _ShortcutCaptureDialog extends StatefulWidget {
  final String title;
  const _ShortcutCaptureDialog({required this.title});

  @override
  State<_ShortcutCaptureDialog> createState() => _ShortcutCaptureDialogState();
}

class _ShortcutCaptureDialogState extends State<_ShortcutCaptureDialog> {
  String _value = 'Nhấn tổ hợp phím...';
  String? _error;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.handled;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape &&
        !HardwareKeyboard.instance.isControlPressed &&
        !HardwareKeyboard.instance.isShiftPressed &&
        !HardwareKeyboard.instance.isAltPressed) {
      setState(() => _value = 'Esc');
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.escape)
      return KeyEventResult.handled;
    final label = KeyboardShortcutsService.normalizeKey(key);
    final combo = KeyboardShortcutsService.formatCombination(
      key: label,
      control: HardwareKeyboard.instance.isControlPressed,
      shift: HardwareKeyboard.instance.isShiftPressed,
      alt: HardwareKeyboard.instance.isAltPressed,
    );
    setState(() {
      _value = combo;
      _error = KeyboardShortcutsService.isValidCombination(combo)
          ? null
          : 'Dùng tối đa một phím bổ trợ + một phím chức năng.';
    });
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Container(
        width: 340,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_value, style: Theme.of(context).textTheme.titleMedium),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 8),
            const Text(
              'Nhấn một phím hoặc tổ hợp gồm phím bổ trợ và một phím khác.',
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      FilledButton(
        onPressed: _error == null && _value != 'Nhấn tổ hợp phím...'
            ? () => Navigator.pop(context, _value)
            : null,
        child: const Text('Áp dụng'),
      ),
    ],
  );
}
