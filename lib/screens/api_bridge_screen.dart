import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../core/app_colors.dart';
import '../services/ai_exceptions.dart';
import '../services/api_server_service.dart';
import '../widgets/alpha_icons.dart';
import '../widgets/animated_nav_icons.dart';

/// Local OpenAI-compatible HTTP API Gateway control panel, configuration console,
/// copyable SDK snippets, request logs, and Web Bridge helper (`alpha-bet.pages.dev`).
class ApiBridgeScreen extends StatefulWidget {
  const ApiBridgeScreen({super.key});

  @override
  State<ApiBridgeScreen> createState() => _ApiBridgeScreenState();
}

class _ApiBridgeScreenState extends State<ApiBridgeScreen> {
  final _server = AlphaApiServerService();
  late final TextEditingController _portController;
  late final TextEditingController _defaultModelController;
  late final TextEditingController _timeoutController;
  late final TextEditingController _originController;
  late final TextEditingController _bridgeUrlController;
  late final TextEditingController _bridgeTokenController;

  bool _allowLan = false;
  bool _defaultStream = false;
  int _maxBodyBytes = AlphaApiServerService.defaultMaxBodyBytes;
  List<String> _allowedOrigins = const [];
  String? _originError;

  bool _loading = true;
  bool _testingHealth = false;
  String? _healthResult;
  bool _healthOk = false;

  bool _errorsOnly = false;
  bool _obscureNativeToken = true;
  bool _obscureBridgeToken = true;
  int _selectedSnippetIndex = 0;

  @override
  void initState() {
    super.initState();
    _portController = TextEditingController(
      text: '${AlphaApiServerService.defaultPort}',
    );
    _defaultModelController = TextEditingController(text: 'alpha/auto');
    _timeoutController = TextEditingController(
      text: '${AlphaApiServerService.defaultTimeoutSeconds}',
    );
    _originController = TextEditingController();
    _bridgeUrlController = TextEditingController(
      text: 'http://127.0.0.1:11480/v1',
    );
    _bridgeTokenController = TextEditingController();
    _init();
  }

  Future<void> _init() async {
    await _server.init();
    if (!mounted) return;
    _portController.text = '${_server.port}';
    _defaultModelController.text = _server.defaultModel;
    _timeoutController.text = '${_server.requestTimeoutSeconds}';
    _bridgeUrlController.text = _server.webBridgeUrl;
    setState(() {
      _allowLan = _server.allowLan;
      _defaultStream = _server.defaultStream;
      _maxBodyBytes = _server.maxBodyBytes;
      _allowedOrigins = _server.allowedOrigins;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _portController.dispose();
    _defaultModelController.dispose();
    _timeoutController.dispose();
    _originController.dispose();
    _bridgeUrlController.dispose();
    _bridgeTokenController.dispose();
    super.dispose();
  }

  Future<void> _saveGatewayConfig({bool showToast = false}) async {
    final port =
        int.tryParse(_portController.text.trim()) ??
        AlphaApiServerService.defaultPort;
    final timeout =
        int.tryParse(_timeoutController.text.trim()) ??
        AlphaApiServerService.defaultTimeoutSeconds;
    await _server.updateConfig(
      port: port.clamp(1, 65535),
      allowLan: _allowLan,
      defaultModel: _defaultModelController.text.trim(),
      defaultStream: _defaultStream,
      requestTimeoutSeconds: timeout,
      maxBodyBytes: _maxBodyBytes,
    );
    if (!mounted) return;
    setState(() {
      _portController.text = '${_server.port}';
      _timeoutController.text = '${_server.requestTimeoutSeconds}';
      _defaultModelController.text = _server.defaultModel;
    });
    if (showToast) {
      final isVi = Localizations.localeOf(context).languageCode == 'vi';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi ? 'Đã lưu cấu hình cổng API.' : 'Gateway configuration saved.',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _toggleServer() async {
    if (_server.isRunning.value) {
      await _server.stop();
      if (mounted) setState(() {});
      return;
    }
    try {
      await _saveGatewayConfig();
      await _server.start(port: _server.port, allowLan: _allowLan);
      if (mounted) setState(() {});
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AiErrorClassifier.redactSecrets(error.toString())),
        ),
      );
    }
  }

  Future<void> _toggleWebBridgePreset(bool enabled) async {
    await _server.setWebBridgeOriginEnabled(enabled);
    if (!mounted) return;
    setState(() => _allowedOrigins = _server.allowedOrigins);
  }

  Future<void> _addOrigin() async {
    final err = await _server.addAllowedOrigin(_originController.text);
    if (!mounted) return;
    if (err != null) {
      setState(() => _originError = err);
      return;
    }
    _originController.clear();
    setState(() {
      _originError = null;
      _allowedOrigins = _server.allowedOrigins;
    });
  }

  Future<void> _removeOrigin(String origin) async {
    await _server.removeAllowedOrigin(origin);
    if (!mounted) return;
    setState(() => _allowedOrigins = _server.allowedOrigins);
  }

  Future<void> _testHealth({required bool isWebBridge}) async {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    setState(() {
      _testingHealth = true;
      _healthResult = null;
      _healthOk = false;
    });
    final sw = Stopwatch()..start();
    try {
      final base = isWebBridge
          ? _bridgeUrlController.text.trim().replaceFirst(RegExp(r'/v1/?$'), '')
          : 'http://127.0.0.1:${_server.port}';
      final cleanBase = base.endsWith('/')
          ? base.substring(0, base.length - 1)
          : base;
      if (isWebBridge) {
        await _server.saveWebBridgeUrl(_bridgeUrlController.text.trim());
      }
      final healthRes = await http
          .get(Uri.parse('$cleanBase/health'))
          .timeout(const Duration(seconds: 6));
      sw.stop();
      if (!mounted) return;
      if (healthRes.statusCode != 200) {
        setState(() {
          _healthOk = false;
          _healthResult =
              'HTTP ${healthRes.statusCode} (${sw.elapsedMilliseconds} ms)';
        });
        return;
      }
      final decodedRaw = jsonDecode(healthRes.body);
      final decoded = decodedRaw is Map
          ? Map<String, dynamic>.from(decodedRaw)
          : const <String, dynamic>{};
      final appName = decoded['app'] ?? 'Alpha';
      final version = decoded['version'] ?? '';
      final localReady = decoded['localAiReady'] == true;

      var detail =
          '$appName $version • OK • ${sw.elapsedMilliseconds} ms • Local AI: ${localReady ? "Ready" : "Off"}';

      var modelsOk = true;
      final tokenToTest = isWebBridge
          ? _bridgeTokenController.text.trim()
          : _server.token;
      if (tokenToTest.isNotEmpty) {
        final modelsRes = await http
            .get(
              Uri.parse('$cleanBase/v1/models'),
              headers: {'Authorization': 'Bearer $tokenToTest'},
            )
            .timeout(const Duration(seconds: 6));
        if (modelsRes.statusCode == 200) {
          final mRaw = jsonDecode(modelsRes.body);
          final mJson = mRaw is Map
              ? Map<String, dynamic>.from(mRaw)
              : const <String, dynamic>{};
          final count = (mJson['data'] as List?)?.length ?? 0;
          detail += ' • $count models';
        } else {
          modelsOk = false;
          detail += ' • /v1/models HTTP ${modelsRes.statusCode}';
        }
      }
      if (!mounted) return;
      setState(() {
        _healthOk = modelsOk;
        _healthResult = detail;
      });
    } catch (error) {
      sw.stop();
      if (!mounted) return;
      final hint = kIsWeb
          ? (isVi
                ? ' (Kiểm tra Allowlist origin https://alpha-bet.pages.dev trên Desktop, Private Network Access trên Chrome/Edge, hoặc Mixed Content trên Safari/Firefox.)'
                : ' (Verify https://alpha-bet.pages.dev is allowlisted on Desktop, Private Network Access on Chrome/Edge, or Mixed Content blocking on Safari/Firefox.)')
          : '';
      setState(() {
        _healthOk = false;
        _healthResult =
            'Error: ${AiErrorClassifier.redactSecrets(error.toString())}$hint';
      });
    } finally {
      if (mounted) setState(() => _testingHealth = false);
    }
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isVi ? 'Đã sao chép' : 'Copied'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final endpoint = 'http://127.0.0.1:${_server.port}/v1';
    final modelForSnippet = _defaultModelController.text.trim().isEmpty
        ? 'alpha/auto'
        : _defaultModelController.text.trim();
    final tokenForSnippet = _server.token.isEmpty
        ? '<YOUR_ALPHA_TOKEN>'
        : _server.token;

    final snippets = <(String, String)>[
      (
        'curl',
        '''
curl $endpoint/chat/completions \\
  -H "Content-Type: application/json" \\
  -H "Authorization: Bearer $tokenForSnippet" \\
  -d '{
    "model": "$modelForSnippet",
    "stream": $_defaultStream,
    "messages": [{"role": "user", "content": "Hello from Alpha Gateway!"}]
  }'
'''.trim(),
      ),
      (
        'Python SDK',
        '''
from openai import OpenAI

client = OpenAI(
    base_url="$endpoint",
    api_key="$tokenForSnippet",
)

resp = client.chat.completions.create(
    model="$modelForSnippet",
    messages=[{"role": "user", "content": "${isVi ? "Viết hàm sắp xếp nhanh bằng Python" : "Write a quicksort function in Python"}"}],
)
print(resp.choices[0].message.content)
'''.trim(),
      ),
      (
        'JavaScript / Fetch',
        '''
const res = await fetch("$endpoint/chat/completions", {
  method: "POST",
  headers: {
    "Content-Type": "application/json",
    "Authorization": "Bearer $tokenForSnippet",
  },
  body: JSON.stringify({
    model: "$modelForSnippet",
    messages: [{ role: "user", content: "Hello Alpha!" }],
  }),
});
const data = await res.json();
console.log(data.choices[0].message.content);
'''.trim(),
      ),
      (
        'VSCode Continue / Cursor',
        '''
{
  "title": "Alpha Local Gateway",
  "provider": "openai",
  "model": "$modelForSnippet",
  "apiBase": "$endpoint",
  "apiKey": "$tokenForSnippet"
}
'''.trim(),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isVi ? 'Cổng API cục bộ' : 'Local API Gateway',
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1040),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (!_server.isSupported)
                      _buildWebBridgeCard(theme, colors, isVi)
                    else
                      _buildNativeServerCard(theme, colors, endpoint, isVi),
                    if (_server.isSupported) ...[
                      const SizedBox(height: 14),
                      _buildAdvancedConfigCard(theme, colors, isVi),
                    ],
                    const SizedBox(height: 14),
                    _buildGuideAndSnippetsCard(
                      theme,
                      colors,
                      endpoint,
                      snippets,
                      isVi,
                    ),
                    if (_server.isSupported) ...[
                      const SizedBox(height: 14),
                      _buildLogsCard(theme, colors, isVi),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildWebBridgeCard(
    ThemeData theme,
    ColorScheme colors,
    bool isVi,
  ) {
    return Card(
      key: const ValueKey('api-web-bridge-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AlphaIcon(AlphaIcons.link, color: colors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isVi ? 'Cầu nối Desktop' : 'Desktop Bridge',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              isVi
                  ? 'Kết nối Web tới cổng Alpha Desktop cục bộ.'
                  : 'Connect Web to your running Alpha Desktop gateway.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            TextField(
              key: const ValueKey('web-bridge-url-field'),
              controller: _bridgeUrlController,
              decoration: InputDecoration(
                isDense: true,
                labelText: isVi ? 'URL Gateway Desktop' : 'Desktop Gateway URL',
                hintText: 'http://127.0.0.1:11480/v1',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('web-bridge-token-field'),
              controller: _bridgeTokenController,
              obscureText: _obscureBridgeToken,
              decoration: InputDecoration(
                isDense: true,
                labelText: isVi
                    ? 'Bearer Token (chỉ lưu trong phiên)'
                    : 'Bearer Token (session-only)',
                suffixIcon: IconButton(
                  onPressed: () => setState(
                    () => _obscureBridgeToken = !_obscureBridgeToken,
                  ),
                  icon: AlphaIcon(
                    _obscureBridgeToken ? AlphaIcons.eye : AlphaIcons.eyeOff,
                    size: 18,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  key: const ValueKey('web-bridge-test-btn'),
                  onPressed: _testingHealth
                      ? null
                      : () => _testHealth(isWebBridge: true),
                  icon: const AlphaIcon(AlphaIcons.shieldCheck, size: 18),
                  label: Text(
                    isVi ? 'Kiểm tra /health' : 'Test /health',
                  ),
                ),
                if (_healthResult != null)
                  _buildHealthPill(colors),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                isVi
                    ? 'Lưu ý trình duyệt:\n'
                        '• Chrome / Edge: hỗ trợ Private Network Access tới 127.0.0.1. Hãy bật preset origin https://alpha-bet.pages.dev trên Alpha Desktop.\n'
                        '• Safari / Firefox: có thể chặn Mixed Content (HTTPS → HTTP). Khi đó hãy mở bản Desktop hoặc dùng HTTPS reverse proxy nội bộ.'
                    : 'Browser notes:\n'
                        '• Chrome / Edge: supports Private Network Access to 127.0.0.1. Enable the https://alpha-bet.pages.dev preset in Alpha Desktop.\n'
                        '• Safari / Firefox: may block Mixed Content (HTTPS → HTTP). Use the native Desktop app or a local HTTPS proxy instead.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNativeServerCard(
    ThemeData theme,
    ColorScheme colors,
    String endpoint,
    bool isVi,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ValueListenableBuilder<bool>(
          valueListenable: _server.isRunning,
          builder: (context, running, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AlphaIcon(
                    running ? AlphaIcons.cloudDone : AlphaIcons.server,
                    color: running ? colors.primary : colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      running
                          ? (isVi ? 'Đang chạy' : 'Running')
                          : (isVi ? 'Đang tắt' : 'Stopped'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    key: const ValueKey('api-server-toggle-btn'),
                    onPressed: _toggleServer,
                    icon: AlphaIcon(
                      running ? AlphaIcons.stop : AlphaIcons.play,
                      size: 16,
                    ),
                    label: Text(
                      running
                          ? (isVi ? 'Dừng' : 'Stop')
                          : (isVi ? 'Bật' : 'Start'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                running
                    ? endpoint
                    : (isVi
                          ? 'Chuẩn OpenAI cục bộ • model alpha/auto.'
                          : 'Local OpenAI-compatible • model alpha/auto.'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  SizedBox(
                    width: 108,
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
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            isVi ? 'Mạng LAN' : 'LAN',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Switch(
                          value: _allowLan,
                          onChanged: running
                              ? null
                              : (v) => setState(() => _allowLan = v),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (_allowLan)
                Container(
                  margin: const EdgeInsets.only(top: 8),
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
                      const AlphaIcon(
                        AlphaIcons.warning,
                        size: 16,
                        color: Colors.amber,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isVi
                              ? 'HTTP không mã hóa — chỉ dùng mạng tin cậy.'
                              : 'Unencrypted HTTP — trusted LAN only.',
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        isDense: true,
                        labelText: 'Bearer Token',
                      ),
                      child: Text(
                        _obscureNativeToken
                            ? '•' * (_server.token.length.clamp(8, 24))
                            : _server.token,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontFamilyFallback: AppColors.monoFontFallback,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: _obscureNativeToken
                        ? (isVi ? 'Hiện' : 'Show')
                        : (isVi ? 'Ẩn' : 'Hide'),
                    onPressed: () => setState(
                      () => _obscureNativeToken = !_obscureNativeToken,
                    ),
                    icon: AlphaIcon(
                      _obscureNativeToken ? AlphaIcons.eye : AlphaIcons.eyeOff,
                      size: 18,
                    ),
                  ),
                  IconButton(
                    tooltip: isVi ? 'Sao chép' : 'Copy',
                    onPressed: () => _copy(_server.token),
                    icon: const AlphaIcon(AlphaIcons.copy),
                  ),
                  AnimatedRefreshButton(
                    tooltip: isVi ? 'Tạo mới' : 'Regenerate',
                    onPressed: () async {
                      await _server.regenerateToken();
                      if (mounted) setState(() {});
                    },
                  ),
                ],
              ),
              if (running) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      key: const ValueKey('api-health-test-btn'),
                      onPressed: _testingHealth
                          ? null
                          : () => _testHealth(isWebBridge: false),
                      icon: const AlphaIcon(AlphaIcons.shieldCheck, size: 18),
                      label: Text(
                        isVi ? 'Kiểm tra /health' : 'Check /health',
                      ),
                    ),
                    if (_healthResult != null) _buildHealthPill(colors),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHealthPill(ColorScheme colors) {
    final tint = _healthOk ? const Color(0xFF16A34A) : colors.error;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tint.withValues(alpha: 0.4)),
      ),
      child: Text(
        _healthResult!,
        style: TextStyle(fontSize: 12, color: tint, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildAdvancedConfigCard(
    ThemeData theme,
    ColorScheme colors,
    bool isVi,
  ) {
    final bodyMb = (_maxBodyBytes / (1024 * 1024));
    final bodyLabel = bodyMb >= 1
        ? '${bodyMb.toStringAsFixed(bodyMb == bodyMb.roundToDouble() ? 0 : 1)} MB'
        : '${(_maxBodyBytes / 1024).round()} KB';
    final bridgeEnabled = _allowedOrigins.contains(
      AlphaApiServerService.webBridgeOrigin,
    );

    return Card(
      key: const ValueKey('api-advanced-config-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isVi ? 'Cấu hình & Allowlist' : 'Config & Allowlist',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    key: const ValueKey('api-default-model-field'),
                    controller: _defaultModelController,
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: isVi ? 'Model mặc định' : 'Default model',
                      hintText: 'alpha/auto',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: TextField(
                    key: const ValueKey('api-timeout-field'),
                    controller: _timeoutController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      isDense: true,
                      labelText: 'Timeout (s)',
                      hintText: '10–300',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    isVi ? 'Stream SSE mặc định' : 'Default SSE stream',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Switch(
                  value: _defaultStream,
                  onChanged: (v) => setState(() => _defaultStream = v),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    isVi ? 'Giới hạn body' : 'Max body',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                Text(
                  bodyLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            Slider(
              key: const ValueKey('api-body-limit-slider'),
              min: AlphaApiServerService.minBodyBytes.toDouble(),
              max: AlphaApiServerService.maxAllowedBodyBytes.toDouble(),
              divisions: 31,
              value: _maxBodyBytes.toDouble().clamp(
                AlphaApiServerService.minBodyBytes.toDouble(),
                AlphaApiServerService.maxAllowedBodyBytes.toDouble(),
              ),
              onChanged: (v) => setState(
                () => _maxBodyBytes = (v / (256 * 1024)).round() * 256 * 1024,
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                key: const ValueKey('api-save-config-btn'),
                onPressed: () => _saveGatewayConfig(showToast: true),
                icon: const AlphaIcon(AlphaIcons.check, size: 16),
                label: Text(isVi ? 'Lưu' : 'Save'),
              ),
            ),
            const Divider(height: 22),
            SwitchListTile(
              key: const ValueKey('api-web-bridge-preset-switch'),
              contentPadding: EdgeInsets.zero,
              value: bridgeEnabled,
              onChanged: _toggleWebBridgePreset,
              title: Text(
                isVi ? 'Cầu nối Web chính thức' : 'Official Web Bridge',
              ),
              subtitle: const Text(AlphaApiServerService.webBridgeOrigin),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('api-origin-input'),
                    controller: _originController,
                    onSubmitted: (_) => _addOrigin(),
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: isVi ? 'Origin (không *)' : 'Origin (no *)',
                      hintText: 'https://domain.com',
                      errorText: _originError,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  key: const ValueKey('api-add-origin-btn'),
                  onPressed: _addOrigin,
                  child: Text(isVi ? 'Thêm' : 'Add'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_allowedOrigins.isEmpty)
              Text(
                isVi ? 'Chưa thêm origin nào.' : 'No origins added.',
                style: theme.textTheme.bodySmall,
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final origin in _allowedOrigins)
                    InputChip(
                      key: ValueKey('origin-chip-$origin'),
                      label: Text(origin),
                      onDeleted: () => _removeOrigin(origin),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildGuideAndSnippetsCard(
    ThemeData theme,
    ColorScheme colors,
    String endpoint,
    List<(String, String)> snippets,
    bool isVi,
  ) {
    final modelLabel = _defaultModelController.text.trim().isEmpty
        ? 'alpha/auto'
        : _defaultModelController.text.trim();
    final activeSnippet = snippets[_selectedSnippetIndex.clamp(0, snippets.length - 1)];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isVi ? 'Mẫu tích hợp' : 'Snippets',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '$endpoint • $modelLabel',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              key: const ValueKey('api-snippet-dropdown'),
              initialValue: _selectedSnippetIndex.clamp(0, snippets.length - 1),
              isExpanded: true,
              decoration: InputDecoration(
                isDense: true,
                labelText: isVi ? 'Chọn mẫu' : 'Template',
              ),
              items: [
                for (var i = 0; i < snippets.length; i++)
                  DropdownMenuItem<int>(
                    value: i,
                    child: Text(
                      snippets[i].$1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _selectedSnippetIndex = value);
                }
              },
            ),
            const SizedBox(height: 12),
            _codeSnippetCard(activeSnippet.$1, activeSnippet.$2),
          ],
        ),
      ),
    );
  }

  Widget _buildLogsCard(
    ThemeData theme,
    ColorScheme colors,
    bool isVi,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ValueListenableBuilder<List<ApiServerLogEntry>>(
          valueListenable: _server.logs,
          builder: (context, items, _) {
            final filtered = _errorsOnly
                ? items.where((e) => e.isError).toList(growable: false)
                : items;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      isVi ? 'Nhật ký request' : 'Request Logs',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    FilterChip(
                      key: const ValueKey('api-log-errors-filter'),
                      label: Text(isVi ? 'Chỉ lỗi' : 'Errors only'),
                      selected: _errorsOnly,
                      onSelected: (v) => setState(() => _errorsOnly = v),
                    ),
                    if (items.isNotEmpty)
                      TextButton(
                        onPressed: _server.clearLogs,
                        child: Text(isVi ? 'Xóa log' : 'Clear'),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (filtered.isEmpty)
                  Text(
                    isVi ? 'Chưa có log.' : 'No logs.',
                    style: theme.textTheme.bodySmall,
                  )
                else
                  ConstrainedBox(
                    key: const ValueKey('api-logs-scroll-container'),
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: Scrollbar(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length > 60 ? 60 : filtered.length,
                        separatorBuilder: (_, _) => const Divider(height: 8),
                        itemBuilder: (_, i) {
                          final entry = filtered[i];
                          return Text(
                            '[${entry.statusCode}] ${entry.method} ${entry.path}'
                            '${entry.latencyMs > 0 ? " (${entry.latencyMs}ms)" : ""}'
                            ' — ${entry.detail}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: entry.isError ? colors.error : null,
                              fontFamily: 'monospace',
                              fontFamilyFallback: AppColors.monoFontFallback,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _codeSnippetCard(String title, String code) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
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
                tooltip: isVi ? 'Sao chép' : 'Copy',
                visualDensity: VisualDensity.compact,
                onPressed: () => _copy(code),
                icon: const AlphaIcon(AlphaIcons.copy, size: 16),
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
