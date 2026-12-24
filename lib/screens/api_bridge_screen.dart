import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../core/app_colors.dart';
import '../services/api_server_service.dart';

/// Local OpenAI-compatible HTTP API Gateway control panel and step-by-step beginner guide.
class ApiBridgeScreen extends StatefulWidget {
  const ApiBridgeScreen({super.key});

  @override
  State<ApiBridgeScreen> createState() => _ApiBridgeScreenState();
}

class _ApiBridgeScreenState extends State<ApiBridgeScreen> {
  final _server = AlphaApiServerService();
  late final TextEditingController _portController;
  bool _allowLan = false;
  bool _loading = true;
  bool _testingSelf = false;
  String? _selfTestResult;

  @override
  void initState() {
    super.initState();
    _portController = TextEditingController(text: '11480');
    _init();
  }

  Future<void> _init() async {
    await _server.init();
    if (!mounted) return;
    _portController.text = '${_server.port}';
    setState(() {
      _allowLan = _server.allowLan;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _portController.dispose();
    super.dispose();
  }

  Future<void> _toggleServer() async {
    if (_server.isRunning.value) {
      await _server.stop();
      setState(() {});
      return;
    }
    final port = int.tryParse(_portController.text.trim()) ?? 11480;
    try {
      await _server.start(port: port, allowLan: _allowLan);
      if (mounted) setState(() {});
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error')),
      );
    }
  }

  Future<void> _selfTest() async {
    setState(() {
      _testingSelf = true;
      _selfTestResult = null;
    });
    try {
      final host = _server.allowLan ? '127.0.0.1' : '127.0.0.1';
      final res = await http.get(
        Uri.parse('http://$host:${_server.port}/v1/models'),
        headers: {'Authorization': 'Bearer ${_server.token}'},
      );
      if (!mounted) return;
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        final count = (decoded['data'] as List?)?.length ?? 0;
        setState(() => _selfTestResult = 'HTTP 200 OK • $count models ready');
      } else {
        setState(() => _selfTestResult = 'HTTP ${res.statusCode}: ${res.body}');
      }
    } catch (error) {
      if (mounted) setState(() => _selfTestResult = 'Error: $error');
    } finally {
      if (mounted) setState(() => _testingSelf = false);
    }
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied'), duration: Duration(seconds: 1)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final endpoint = 'http://127.0.0.1:${_server.port}/v1';

    final curlSample = '''
curl $endpoint/chat/completions \\
  -H "Content-Type: application/json" \\
  -H "Authorization: Bearer ${_server.token}" \\
  -d '{
    "model": "alpha/auto",
    "messages": [{"role": "user", "content": "Hello from external app!"}]
  }'
'''.trim();

    final pythonSample = '''
from openai import OpenAI

client = OpenAI(
    base_url="$endpoint",
    api_key="${_server.token}",
)

resp = client.chat.completions.create(
    model="alpha/auto",
    messages=[{"role": "user", "content": "Viết hàm sắp xếp nhanh bằng Python"}],
)
print(resp.choices[0].message.content)
'''.trim();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isVi ? 'Cổng API cục bộ & hướng dẫn' : 'Local API Gateway & Guide',
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: ValueListenableBuilder<bool>(
                          valueListenable: _server.isRunning,
                          builder: (context, running, _) => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Icon(
                                      running
                                          ? Icons.cloud_done_rounded
                                          : Icons.dns_outlined,
                                      color: running
                                          ? colors.primary
                                          : colors.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _server.isSupported
                                              ? (running
                                                    ? (isVi
                                                          ? 'API Server đang chạy tại $endpoint'
                                                          : 'API Server Listening at $endpoint')
                                                    : (isVi
                                                          ? 'API Server đang tắt'
                                                          : 'API Server Stopped'))
                                              : (isVi
                                                    ? 'Chế độ xem trước trên Web'
                                                    : 'Web Preview Mode'),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          isVi
                                              ? 'Cho phép VSCode, Python, Open WebUI, n8n gọi vào Alpha như API chuẩn OpenAI (dùng model "alpha/auto" để AI Local tự chọn model P/P cao nhất).'
                                              : 'Let Python, VSCode, Open WebUI, or n8n call Alpha via standard OpenAI API ("alpha/auto" uses Local Orchestrator + P/P routing).',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (_server.isSupported) ...[
                                    const SizedBox(width: 14),
                                    FilledButton.icon(
                                      onPressed: _toggleServer,
                                      icon: Icon(
                                        running
                                            ? Icons.stop_rounded
                                            : Icons.play_arrow_rounded,
                                      ),
                                      label: Text(
                                        running
                                            ? (isVi ? 'Dừng' : 'Stop')
                                            : (isVi ? 'Bật server' : 'Start'),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (_server.isSupported) ...[
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    SizedBox(
                                      width: 120,
                                      child: TextField(
                                        controller: _portController,
                                        enabled: !running,
                                        keyboardType: TextInputType.number,
                                        decoration: const InputDecoration(
                                          isDense: true,
                                          labelText: 'Port',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: SwitchListTile(
                                        contentPadding: EdgeInsets.zero,
                                        value: _allowLan,
                                        onChanged: running
                                            ? null
                                            : (v) =>
                                                  setState(() => _allowLan = v),
                                        title: Text(
                                          isVi
                                              ? 'Mở cho mạng LAN'
                                              : 'Allow LAN access',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_allowLan)
                                  Container(
                                    margin: const EdgeInsets.only(top: 6),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: Colors.amber.withValues(alpha: 0.5),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.warning_amber_rounded,
                                          size: 16,
                                          color: Colors.amber,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            isVi
                                                ? 'Cảnh báo: Chế độ LAN dùng HTTP không mã hóa. Chỉ bật trên mạng nội bộ tin cậy.'
                                                : 'Warning: LAN mode uses unencrypted HTTP. Enable only on trusted private networks.',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: InputDecorator(
                                        decoration: InputDecoration(
                                          isDense: true,
                                          labelText: 'Bearer Token',
                                        ),
                                        child: Text(
                                          _server.token,
                                          style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontFamilyFallback:
                                                AppColors.monoFontFallback,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      tooltip: 'Copy Token',
                                      onPressed: () => _copy(_server.token),
                                      icon: const Icon(Icons.copy_rounded),
                                    ),
                                    IconButton(
                                      tooltip: isVi
                                          ? 'Tạo token mới'
                                          : 'Regenerate',
                                      onPressed: () async {
                                        await _server.regenerateToken();
                                        if (mounted) setState(() {});
                                      },
                                      icon: const Icon(Icons.refresh_rounded),
                                    ),
                                  ],
                                ),
                                if (running) ...[
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      OutlinedButton.icon(
                                        onPressed:
                                            _testingSelf ? null : _selfTest,
                                        icon: const Icon(
                                          Icons.health_and_safety_outlined,
                                          size: 18,
                                        ),
                                        label: Text(
                                          isVi
                                              ? 'Tự kiểm tra API'
                                              : 'Test Local API',
                                        ),
                                      ),
                                      if (_selfTestResult != null) ...[
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            _selfTestResult!,
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isVi
                                  ? 'Hướng dẫn từng bước cho người mới bắt đầu'
                                  : 'Step-by-Step Guide for Beginners',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              isVi
                                  ? 'Bước 1: Thêm ít nhất 1 API key (Google Gemini hoặc OpenRouter có gói miễn phí) trong cài đặt.\n'
                                      'Bước 2: Bấm nút "Bật server" ở trên để Alpha mở cổng OpenAI-compatible cục bộ.\n'
                                      'Bước 3: Ở ứng dụng bên ngoài (Python, VSCode Continue, Cursor, n8n...), điền:\n'
                                      '   • Base URL: $endpoint\n'
                                      '   • API key: ${_server.token}\n'
                                      '   • Model: alpha/auto (để AI Local tự chọn model P/P cao nhất và tự xoay key!)'
                                  : 'Step 1: Add at least one provider API Key in Settings.\n'
                                      'Step 2: Click Start above to launch Alpha\'s local OpenAI-compatible gateway.\n'
                                      'Step 3: In any external tool (Python, Continue, Open WebUI), set:\n'
                                      '   • Base URL: $endpoint\n'
                                      '   • API Key: ${_server.token}\n'
                                      '   • Model: alpha/auto (uses Local Orchestrator + P/P routing!)',
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 14),
                            _codeSnippetCard('curl', curlSample),
                            const SizedBox(height: 10),
                            _codeSnippetCard('Python SDK', pythonSample),
                          ],
                        ),
                      ),
                    ),
                    if (_server.isSupported) ...[
                      const SizedBox(height: 14),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: ValueListenableBuilder<List<ApiServerLogEntry>>(
                            valueListenable: _server.logs,
                            builder: (context, items, _) => Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isVi ? 'Nhật ký request' : 'Request Logs',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                if (items.isEmpty)
                                  Text(
                                    isVi
                                        ? 'Chưa có request nào.'
                                        : 'No requests yet.',
                                    style: theme.textTheme.bodySmall,
                                  )
                                else
                                  for (final entry in items.take(10))
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 3,
                                      ),
                                      child: Text(
                                        '[${entry.statusCode}] ${entry.method} ${entry.path} — ${entry.detail}',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              fontFamily: 'monospace',
                                              fontFamilyFallback:
                                                  AppColors.monoFontFallback,
                                            ),
                                      ),
                                    ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  Widget _codeSnippetCard(String title, String code) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              IconButton(
                tooltip: 'Copy',
                visualDensity: VisualDensity.compact,
                onPressed: () => _copy(code),
                icon: const Icon(Icons.copy_rounded, size: 16),
              ),
            ],
          ),
          SelectableText(
            code,
            style: const TextStyle(
              fontSize: 12.5,
              fontFamily: 'monospace',
              fontFamilyFallback: AppColors.monoFontFallback,
            ),
          ),
        ],
      ),
    );
  }
}
