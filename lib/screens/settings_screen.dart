import 'package:flutter/material.dart';

import '../services/settings_service.dart';
import '../services/atl_service.dart';
import '../core/theme_manager.dart';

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
  String? _atlVersion;
  bool _isUpdatingAtl = false;

  @override
  void initState() {
    super.initState();
    _load();
    _loadAtlVersion();
  }

  Future<void> _load() async {
    final key = await _service.getApiKey();

    if (key != null && mounted) {
      _controller.text = key;
    }
  }

  Future<void> _loadAtlVersion() async {
    final atl = await _atlService.getLocalAtl();

    if (mounted) {
      setState(() {
        _atlVersion = atl['version'] ?? 'Chưa có (chưa từng tải)';
      });
    }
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

      if (!hasUpdate) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không có bản cập nhật mới.'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cập nhật ATL thất bại: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdatingAtl = false);
      }
    }
  }

  Future<void> _save() async {
    await _service.saveApiKey(_controller.text.trim());

    if (!mounted) return;

    Navigator.pop(context, true);
  }

  Future<void> _selectTheme(AppThemeMode mode) async {
    await _themeManager.setTheme(mode);
  }

  Widget _buildThemeOption({
    required AppThemeMode mode,
    required AppThemeMode selectedMode,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    final selected = selectedMode == mode;
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide.none,
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color,
          child: Icon(icon, color: Colors.white),
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: selected
            ? Icon(
                Icons.check_circle_rounded,
                color: theme.colorScheme.primary,
              )
            : const Icon(Icons.circle_outlined),
        selected: selected,
        onTap: () => _selectTheme(mode),
      ),
    );
  }

  Widget _buildSettingsContent(AppThemeMode selectedMode) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // APPEARANCE
          const Text(
            'Appearance',
            style: TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),

          _buildThemeOption(
            mode: AppThemeMode.light,
            selectedMode: selectedMode,
            title: 'Light Mode',
            subtitle: 'Giao diện sáng',
            icon: Icons.light_mode_rounded,
            color: const Color(0xFFDAA520),
          ),

          _buildThemeOption(
            mode: AppThemeMode.dark,
            selectedMode: selectedMode,
            title: 'Dark Mode',
            subtitle: 'Giao diện tối',
            icon: Icons.dark_mode_rounded,
            color: const Color(0xFF292929),
          ),

          _buildThemeOption(
            mode: AppThemeMode.gray,
            selectedMode: selectedMode,
            title: 'Gray Mode',
            subtitle: 'Giao diện xám trung tính',
            icon: Icons.contrast_rounded,
            color: const Color(0xFF555961),
          ),

          const SizedBox(height: 24),

          // API KEY
          const Text(
            'Gemini API Key',
            style: TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),

          TextField(
            controller: _controller,
            obscureText: _obscure,
            decoration: InputDecoration(
              filled: true,
              fillColor: Theme.of(context).colorScheme.surface,
              hintText: 'AIzaSyD-xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx',
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: () {
                  setState(() => _obscure = !_obscure);
                },
              ),
            ),
          ),

          const SizedBox(height: 24),

          // ATL
          const Text(
            'Hệ thống quy tắc ATL',
            style: TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),

          Card(
            elevation: 0,
            color: Theme.of(context).colorScheme.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide.none,
            ),
            child: ListTile(
              leading: const Icon(Icons.rule),
              title: const Text('Phiên bản ATL hiện tại'),
              subtitle: Text(
                _atlVersion ?? 'Đang tải...',
              ),
              trailing: _isUpdatingAtl
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : IconButton(
                      icon: const Icon(Icons.download),
                      tooltip: 'Cập nhật thủ công',
                      onPressed: _manualUpdateAtl,
                    ),
            ),
          ),

          const SizedBox(height: 32),

          // SAVE
          FilledButton(
            onPressed: _save,
            child: const Text('Save'),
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
    return ValueListenableBuilder<AppThemeMode>(
      valueListenable: _themeManager.themeMode,
      builder: (context, mode, _) {
        return _buildSettingsContent(mode);
      },
    );
  }
}
