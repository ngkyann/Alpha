import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

enum ModelCategory {
  textOut,
  image,
  video,
  audio,
  embedding,
  other,
}

enum ModelStatus {
  available,
  unavailable,
  notTested,
}

class AvailableAiModel {
  final String name;
  final String displayName;
  final String description;
  final ModelCategory category;
  final ModelStatus status;
  final List<String> methods;
  final int? rpd;

  const AvailableAiModel({
    required this.name,
    required this.displayName,
    required this.description,
    required this.category,
    required this.status,
    required this.methods,
    this.rpd,
  });

  String get categoryLabel {
    switch (category) {
      case ModelCategory.textOut:
        return 'Text-out / Chat';
      case ModelCategory.image:
        return 'Image Generation';
      case ModelCategory.video:
        return 'Video Generation';
      case ModelCategory.audio:
        return 'Audio / Live';
      case ModelCategory.embedding:
        return 'Embedding';
      case ModelCategory.other:
        return 'Other / Specialized';
    }
  }

  String get statusLabel {
    switch (status) {
      case ModelStatus.available:
        return 'Available';
      case ModelStatus.unavailable:
        return 'Unavailable';
      case ModelStatus.notTested:
        return 'Chưa kiểm tra / lỗi tạm thời';
    }
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'displayName': displayName,
        'description': description,
        'category': category.name,
        'status': status.name,
        'methods': methods,
        'rpd': rpd,
      };

  factory AvailableAiModel.fromJson(Map<String, dynamic> json) {
    return AvailableAiModel(
      name: json['name'] as String,
      displayName: json['displayName'] as String? ?? json['name'] as String,
      description: json['description'] as String? ?? '',
      category: ModelCategory.values.firstWhere(
        (e) => e.name == json['category'],
        orElse: () => ModelCategory.other,
      ),
      status: ModelStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => ModelStatus.notTested,
      ),
      methods: (json['methods'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      rpd: json['rpd'] as int?,
    );
  }

  AvailableAiModel copyWith({ModelStatus? status}) {
    return AvailableAiModel(
      name: name,
      displayName: displayName,
      description: description,
      category: category,
      status: status ?? this.status,
      methods: methods,
      rpd: rpd,
    );
  }
}

class ModelDiscoveryService {
  static const String _baseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models';

  static const String _cachePrefix = 'discovered_models_cache_v2_';
  static const Duration _cacheDuration = Duration(hours: 24);

  // Danh sách model Text-out mà app chủ động hỗ trợ.
  // Các model này được xếp vào Text-out trước khi xét keyword/method khác.
  static const List<String> freeModels = [
    'gemini-3.5-flash-lite',
    'gemini-3.1-flash-lite',
    'gemini-2.5-flash-lite',
    'gemini-3-flash',
    'gemini-3.6-flash',
    'gemini-3.7-flash',
    'gemini-3.8-flash',
    'gemini-4-hydrogen',
  ];

  static const Map<String, int> _rpdByModel = {};

  static const List<String> _imageKeywords = [
    'imagen',
    'image',
    'nano-banana',
  ];

  static const List<String> _videoKeywords = [
    'veo',
    'video',
  ];

  static const List<String> _audioKeywords = [
    'tts',
    'transcribe',
    'speech',
    'audio',
    'live',
    'native-audio',
    'music',
  ];

  static const List<String> _otherKeywords = [
    'computer-use',
    'computer_use',
    'deep-research',
    'deep_research',
    'research',
    'agent',
    'antigravity',
    'robotics',
  ];

  // Ngăn nhiều nơi gọi getModels cùng lúc tạo nhiều lượt test cho cùng API key.
  final Map<String, Future<List<AvailableAiModel>>> _inFlight = {};

  String _fingerprint(String value) {
    var hash = 0xcbf29ce484222325;

    for (final byte in utf8.encode(value)) {
      hash ^= byte;
      hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }

    return hash.toRadixString(16);
  }

  String _normalizeName(String name) {
    return name.startsWith('models/') ? name.substring(7) : name;
  }

  ModelCategory _classify(
    String name,
    String displayName,
    List<String> methods,
  ) {
    final normalizedName = _normalizeName(name).toLowerCase();
    final value = '$normalizedName ${displayName.toLowerCase()}';

    // Ưu tiên whitelist trước các keyword khác để tránh phân loại nhầm.
    if (freeModels.contains(normalizedName)) {
      return ModelCategory.textOut;
    }

    bool containsKeyword(List<String> keywords) {
      return keywords.any(value.contains);
    }

    if (methods.contains('generateVideos') || containsKeyword(_videoKeywords)) {
      return ModelCategory.video;
    }

    // Không dùng methods.contains('predict') chung chung vì predict
    // không đồng nghĩa mọi model đều là model tạo ảnh.
    if (containsKeyword(_imageKeywords)) {
      return ModelCategory.image;
    }

    if (methods.contains('bidiGenerateContent') ||
        containsKeyword(_audioKeywords)) {
      return ModelCategory.audio;
    }

    if (methods.contains('embedContent') ||
        containsKeyword(['embedding', 'embed'])) {
      return ModelCategory.embedding;
    }

    if (containsKeyword(_otherKeywords)) {
      return ModelCategory.other;
    }

    if (methods.contains('generateContent')) {
      return ModelCategory.textOut;
    }

    return ModelCategory.other;
  }

  Future<List<AvailableAiModel>?> _readFreshCache(String apiKey) async {
    final prefs = await SharedPreferences.getInstance();
    final cacheKey = '$_cachePrefix${_fingerprint(apiKey)}';
    final raw = prefs.getString(cacheKey);

    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        // Cache phiên bản cũ không có timestamp, nên không dùng làm cache
        // hợp lệ; lần này sẽ tải và kiểm tra lại rồi ghi cache v2.
        return null;
      }

      final checkedAtMs = decoded['checkedAt'] as int?;
      final rawModels = decoded['models'] as List<dynamic>?;

      if (checkedAtMs == null || rawModels == null) return null;

      final checkedAt = DateTime.fromMillisecondsSinceEpoch(
        checkedAtMs,
        isUtc: true,
      );
      final age = DateTime.now().toUtc().difference(checkedAt);

      if (age.isNegative || age >= _cacheDuration) return null;

      return rawModels
          .map(
            (item) => AvailableAiModel.fromJson(
              item as Map<String, dynamic>,
            ),
          )
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCache(
    String apiKey,
    List<AvailableAiModel> models,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final cacheKey = '$_cachePrefix${_fingerprint(apiKey)}';

    await prefs.setString(
      cacheKey,
      jsonEncode({
        'checkedAt': DateTime.now().toUtc().millisecondsSinceEpoch,
        'models': models.map((e) => e.toJson()).toList(),
      }),
    );
  }

  Future<List<AvailableAiModel>> getModels(
    String apiKey, {
    bool forceRefresh = false,
  }) async {
    final key = apiKey.trim();
    if (key.isEmpty) {
      throw Exception('Vui lòng nhập Gemini API Key.');
    }

    final fingerprint = _fingerprint(key);
    final activeRequest = _inFlight[fingerprint];
    if (activeRequest != null) return activeRequest;

    final future = _getModelsInternal(key);
    _inFlight[fingerprint] = future;

    try {
      return await future;
    } finally {
      if (identical(_inFlight[fingerprint], future)) {
        _inFlight.remove(fingerprint);
      }
    }
  }

  Future<List<AvailableAiModel>> _getModelsInternal(String apiKey) async {
    // Cache có hiệu lực 24 giờ. Không có thao tác tải lại nào được phép
    // bỏ qua mốc này; forceRefresh được giữ trong chữ ký để tương thích code cũ.
    final cached = await _readFreshCache(apiKey);
    if (cached != null) return cached;

    final models = <AvailableAiModel>[];
    final seen = <String>{};
    String? pageToken;

    do {
      final uri = Uri.parse(_baseUrl).replace(
        queryParameters: {
          'pageSize': '1000',
          if (pageToken != null) 'pageToken': pageToken,
        },
      );

      final response = await http.get(
        uri,
        headers: {'x-goog-api-key': apiKey},
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception(
          'Không thể tải danh sách model '
          '(${response.statusCode}): ${response.body}',
        );
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final items = data['models'] as List<dynamic>? ?? [];

      for (final item in items) {
        final model = item as Map<String, dynamic>;
        final rawName = model['name'] as String? ?? '';
        if (rawName.isEmpty) continue;

        final name = _normalizeName(rawName);
        final normalizedName = name.toLowerCase();
        if (!seen.add(normalizedName)) continue;

        final methods =
            (model['supportedGenerationMethods'] as List<dynamic>? ?? [])
                .map((e) => e.toString())
                .toList();

        final displayName = model['displayName'] as String? ?? name;
        final category = _classify(name, displayName, methods);

        models.add(
          AvailableAiModel(
            name: name,
            displayName: displayName,
            description: model['description'] as String? ?? '',
            category: category,
            status: ModelStatus.notTested,
            methods: methods,
            rpd: _rpdByModel[normalizedName],
          ),
        );
      }

      pageToken = data['nextPageToken'] as String?;
    } while (pageToken != null && pageToken.isNotEmpty);

    // Bổ sung whitelist nếu API list không trả về một model trong danh sách.
    // Probe thực tế sẽ quyết định model đó Available hay Unavailable.
    for (final name in freeModels) {
      if (seen.add(name)) {
        models.add(
          AvailableAiModel(
            name: name,
            displayName: name,
            description: 'Gemini Text-out model',
            category: ModelCategory.textOut,
            status: ModelStatus.notTested,
            methods: const ['generateContent'],
          ),
        );
      }
    }

    final testedModels = await _testTextModels(apiKey, models);
    _sortModels(testedModels);
    await _saveCache(apiKey, testedModels);

    return testedModels;
  }

  Future<List<AvailableAiModel>> _testTextModels(
    String apiKey,
    List<AvailableAiModel> models,
  ) async {
    final result = List<AvailableAiModel>.from(models);
    final textIndexes = <int>[];

    for (var i = 0; i < result.length; i++) {
      if (result[i].category == ModelCategory.textOut) {
        textIndexes.add(i);
      }
    }

    // Test tối đa 3 model cùng lúc để giảm thời gian chờ nhưng không tạo
    // một đợt request quá lớn.
    const batchSize = 3;

    for (var start = 0; start < textIndexes.length; start += batchSize) {
      final batchIndexes = textIndexes.skip(start).take(batchSize).toList();

      final statuses = await Future.wait(
        batchIndexes.map(
          (index) => _testTextModel(apiKey, result[index].name),
        ),
      );

      for (var i = 0; i < batchIndexes.length; i++) {
        final index = batchIndexes[i];
        result[index] = result[index].copyWith(status: statuses[i]);
      }
    }

    return result;
  }

  Future<ModelStatus> _testTextModel(
    String apiKey,
    String modelName,
  ) async {
    try {
      final uri = Uri.parse('$_baseUrl/$modelName:generateContent');

      final response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey,
            },
            body: jsonEncode({
              'contents': [
                {
                  'role': 'user',
                  'parts': [
                    {'text': 'Reply with OK.'}
                  ],
                }
              ],
              'generationConfig': {
                'maxOutputTokens': 2,
              },
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final candidates = data['candidates'] as List<dynamic>? ?? [];
        return candidates.isNotEmpty
            ? ModelStatus.available
            : ModelStatus.notTested;
      }

      // Các lỗi xác thực/model không hỗ trợ là unavailable.
      if (response.statusCode == 400 ||
          response.statusCode == 401 ||
          response.statusCode == 403 ||
          response.statusCode == 404) {
        return ModelStatus.unavailable;
      }

      // 429, 5xx... có thể là lỗi tạm thời; không kết luận model hỏng.
      return ModelStatus.notTested;
    } on TimeoutException {
      return ModelStatus.notTested;
    } catch (_) {
      return ModelStatus.notTested;
    }
  }

  void _sortModels(List<AvailableAiModel> models) {
    const order = {
      ModelCategory.textOut: 0,
      ModelCategory.image: 1,
      ModelCategory.video: 2,
      ModelCategory.audio: 3,
      ModelCategory.embedding: 4,
      ModelCategory.other: 5,
    };

    models.sort((a, b) {
      final groupComparison = order[a.category]!.compareTo(order[b.category]!);
      if (groupComparison != 0) return groupComparison;

      return a.displayName.compareTo(b.displayName);
    });
  }
}
