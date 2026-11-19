import 'package:flutter/material.dart';
import '../services/settings_service.dart';
import '../services/atl_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _controller = TextEditingController();
  final _service = SettingsService();
  final _atlService = AtlService();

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
      setState(() => _controller.text = key);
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
    setState(() => _isUpdatingAtl = true);

    // Gọi service tải
    final hasUpdate = await _atlService.checkAndDownload(
      onStatus: (status) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(status), duration: const Duration(seconds: 1)),
          );
        }
      },
    );

    if (mounted) {
      await _loadAtlVersion(); // Load lại version mới
      setState(() => _isUpdatingAtl = false);

      if (!hasUpdate) {
        // Có thể hiển thị thêm thông báo nếu cần
      }
    }
  }

  Future<void> _save() async {
    await _service.saveApiKey(_controller.text.trim());
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // PHẦN 1: API KEY
          const Text('Gemini API Key',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            obscureText: _obscure,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              hintText: 'AIza...',
              suffixIcon: IconButton(
                icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // PHẦN 2: ATL (AI Tag Language)
          const Text('Hệ thống quy tắc ATL',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.rule),
              title: const Text('Phiên bản ATL hiện tại'),
              subtitle: Text(_atlVersion ?? 'Đang tải...'),
              trailing: _isUpdatingAtl
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : IconButton(
                      icon: const Icon(Icons.download),
                      tooltip: 'Cập nhật thủ công',
                      onPressed: _manualUpdateAtl,
                    ),
            ),
          ),
          const SizedBox(height: 32),

          // NÚT LƯU
          FilledButton(
            onPressed: _save,
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
