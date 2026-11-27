import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_version.dart';
import '../core/theme_manager.dart';
import '../core/locale_manager.dart';
import '../l10n/app_localizations.dart';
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
  final LocaleManager _localeManager = LocaleManager();

  bool _obscure = true;
  bool _editingApiKey = false;
  bool _settingsChanged = false;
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
    if (mounted) {
      // Keep only the actual version in state so the fallback follows locale changes.
      setState(() => _atlVersion = atl['version']);
    }
  }

  Future<void> _manualUpdateAtl() async {
    final l10n = AppLocalizations.of(context);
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
      if (!hasUpdate) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.atlUpdateNone)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.atlUpdateFailed(e))));
      }
    } finally {
      if (mounted) setState(() => _isUpdatingAtl = false);
    }
  }

  Future<void> _saveApiKey() async {
    final l10n = AppLocalizations.of(context);
    await _service.saveApiKey(_controller.text.trim());
    if (!mounted) return;
    setState(() {
      _editingApiKey = false;
      _settingsChanged = true;
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.apiKeySaved)));
  }

  Future<void> _selectTheme(AppThemeMode mode) => _themeManager.setTheme(mode);

  String _themeName(AppLocalizations l10n, AppThemeMode mode) => switch (mode) {
    AppThemeMode.light => l10n.lightMode,
    AppThemeMode.dark => l10n.darkMode,
    AppThemeMode.gray => l10n.grayMode,
  };

  IconData _themeIcon(AppThemeMode mode) => switch (mode) {
    AppThemeMode.light => Icons.light_mode_rounded,
    AppThemeMode.dark => Icons.dark_mode_rounded,
    AppThemeMode.gray => Icons.contrast_rounded,
  };

  Future<void> _editShortcut(ShortcutDefinition definition) async {
    final l10n = AppLocalizations.of(context);
    if (!definition.editable) return;
    final value = await showDialog<String>(
      context: context,
      builder: (_) =>
          _ShortcutCaptureDialog(title: definition.localizedLabel(l10n)),
    );
    if (value == null || !mounted) return;
    if (!KeyboardShortcutsService.isValidCombination(value)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.invalidShortcut)));
      return;
    }
    final duplicate = _shortcuts.entries.any(
      (entry) =>
          entry.key != definition.id &&
          entry.value.toLowerCase() == value.toLowerCase(),
    );
    if (duplicate) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.duplicateShortcut)));
      return;
    }
    final updated = Map<String, String>.from(_shortcuts)
      ..[definition.id] = value;
    await _service.saveKeyboardShortcuts(updated);
    if (mounted) {
      setState(() {
        _shortcuts = updated;
        _settingsChanged = true;
      });
    }
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
  );

  Widget _surface({required Widget child}) =>
      Card(margin: EdgeInsets.zero, child: child);

  Widget _buildAppearance(AppThemeMode mode) {
    final l10n = AppLocalizations.of(context);
    return _surface(
      child: PopupMenuButton<AppThemeMode>(
        tooltip: l10n.changeTheme,
        onSelected: _selectTheme,
        color: Theme.of(context).colorScheme.surface,
        elevation: 8,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.8),
          ),
        ),
        menuPadding: const EdgeInsets.symmetric(vertical: 8),
        itemBuilder: (_) => AppThemeMode.values
            .map(
              (item) => PopupMenuItem<AppThemeMode>(
                value: item,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: item == mode
                        ? Theme.of(
                            context,
                          ).colorScheme.primary.withValues(alpha: 0.10)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(_themeIcon(item), size: 20),
                      const SizedBox(width: 12),
                      Expanded(child: Text(_themeName(l10n, item))),
                      if (item == mode)
                        Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                    ],
                  ),
                ),
              ),
            )
            .toList(),
        child: ListTile(
          leading: CircleAvatar(child: Icon(_themeIcon(mode))),
          title: Text(l10n.theme),
          subtitle: Text(_themeName(l10n, mode)),
          trailing: const Icon(Icons.expand_more_rounded),
        ),
      ),
    );
  }

  Widget _buildApiKey() {
    final l10n = AppLocalizations.of(context);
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
                labelText: l10n.geminiApiKey,
                hintText: l10n.apiKeyNotSet,
                suffixIcon: IconButton(
                  tooltip: _obscure ? l10n.showApiKey : l10n.hideApiKey,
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
              child: FilledButton.icon(
                onPressed: _editingApiKey
                    ? _saveApiKey
                    : () => setState(() => _editingApiKey = true),
                icon: Icon(
                  _editingApiKey ? Icons.save_outlined : Icons.edit_outlined,
                ),
                label: Text(_editingApiKey ? l10n.save : l10n.editApiKey),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAlphaLogo() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: GestureDetector(
          onTap: () => Navigator.of(dialogContext).pop(),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 360),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Theme.of(dialogContext).colorScheme.surface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Image.asset(
              'assets/images/alpha_logo.png',
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) =>
                  const Icon(Icons.broken_image_outlined, size: 72),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSystemInfo() {
    final l10n = AppLocalizations.of(context);
    return _surface(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.rule_outlined),
            title: Text(l10n.atlVersion),
            subtitle: Text(_atlVersion ?? l10n.atlNeverLoaded),
            trailing: _isUpdatingAtl
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : IconButton(
                    tooltip: l10n.updateAtl,
                    onPressed: _manualUpdateAtl,
                    icon: const Icon(Icons.download_rounded),
                  ),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Alpha'),
            subtitle: Text(l10n.alphaAiAssistant),
            trailing: const Icon(Icons.open_in_full_rounded, size: 18),
            onTap: _showAlphaLogo,
          ),
          ListTile(
            leading: const Icon(Icons.tag),
            title: Text(l10n.appVersion),
            subtitle: Text(AppVersion.display),
          ),
        ],
      ),
    );
  }

  Widget _buildShortcuts() {
    final l10n = AppLocalizations.of(context);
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
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  l10n.function,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  l10n.shortcut,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(),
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
                  child: Text(item.localizedLabel(l10n)),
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
                      ? l10n.editShortcut
                      : l10n.fixedShortcut,
                  onPressed: item.editable ? () => _editShortcut(item) : null,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildLanguage(Locale locale) {
    final l10n = AppLocalizations.of(context);
    String languageName(String code) =>
        code == 'vi' ? l10n.vietnamese : l10n.english;

    return _surface(
      child: PopupMenuButton<Locale>(
        tooltip: l10n.language,
        onSelected: (value) async {
          await _localeManager.setLocale(value);
          if (!mounted) return;
          setState(() => _settingsChanged = true);
        },
        itemBuilder: (_) => AppLocalizations.supportedLocales
            .map(
              (item) => PopupMenuItem<Locale>(
                value: item,
                child: Row(
                  children: [
                    Expanded(child: Text(languageName(item.languageCode))),
                    if (item.languageCode == locale.languageCode)
                      Icon(
                        Icons.check_rounded,
                        size: 18,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                  ],
                ),
              ),
            )
            .toList(),
        child: ListTile(
          leading: const Icon(Icons.language_rounded),
          title: Text(l10n.language),
          subtitle: Text(languageName(locale.languageCode)),
          trailing: const Icon(Icons.expand_more_rounded),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _atlService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) Navigator.of(context).pop(_settingsChanged);
      },
      child: ValueListenableBuilder<AppThemeMode>(
        valueListenable: _themeManager.themeMode,
        builder: (context, mode, _) => Scaffold(
          appBar: AppBar(title: Text(AppLocalizations.of(context).settings)),
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _sectionTitle(AppLocalizations.of(context).language),
                    _buildLanguage(Localizations.localeOf(context)),
                    const SizedBox(height: 22),
                    _sectionTitle(AppLocalizations.of(context).appearance),
                    _buildAppearance(mode),
                    const SizedBox(height: 22),
                    _sectionTitle(AppLocalizations.of(context).geminiApiKey),
                    _buildApiKey(),
                    const SizedBox(height: 22),
                    _sectionTitle(
                      AppLocalizations.of(context).systemInformation,
                    ),
                    _buildSystemInfo(),
                    const SizedBox(height: 22),
                    _sectionTitle(
                      AppLocalizations.of(context).keyboardShortcuts,
                    ),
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
  String _value = '';
  String? _error;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.handled;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape &&
        !HardwareKeyboard.instance.isControlPressed &&
        !HardwareKeyboard.instance.isShiftPressed &&
        !HardwareKeyboard.instance.isAltPressed) {
      setState(() {
        _value = 'Esc';
        _error = null;
      });
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.escape) {
      return KeyEventResult.handled;
    }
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
          : AppLocalizations.of(context).invalidShortcut;
    });
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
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
              Text(
                _value.isEmpty ? l10n.pressShortcut : _value,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 8),
              Text(l10n.shortcutInstruction),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _value.isNotEmpty && _error == null
              ? () => Navigator.pop(context, _value)
              : null,
          child: Text(l10n.apply),
        ),
      ],
    );
  }
}
