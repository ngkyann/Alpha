import 'dart:async';
import 'dart:convert';

/// Unified AI failure categories across Gemini, OpenAI-compatible, and Local AI.
enum AiErrorKind {
  authInvalid,
  insufficientQuota,
  rateLimited,
  modelNotFound,
  badRequest,
  timeout,
  serverError,
  networkOrCors,
  cancelled,
  unknown,
}

class AiProviderException implements Exception {
  final AiErrorKind kind;
  final String message;
  final int? statusCode;
  final Duration? retryAfter;
  final String? providerId;
  final String? modelId;
  final String? keyId;

  const AiProviderException({
    required this.kind,
    required this.message,
    this.statusCode,
    this.retryAfter,
    this.providerId,
    this.modelId,
    this.keyId,
  });

  /// True when trying another key or model can reasonably recover.
  bool get allowsFallback => switch (kind) {
    AiErrorKind.authInvalid ||
    AiErrorKind.insufficientQuota ||
    AiErrorKind.rateLimited ||
    AiErrorKind.modelNotFound ||
    AiErrorKind.timeout ||
    AiErrorKind.networkOrCors ||
    AiErrorKind.serverError => true,
    AiErrorKind.badRequest ||
    AiErrorKind.cancelled ||
    AiErrorKind.unknown => false,
  };

  /// True when the entire API key should be marked unhealthy/cooled down.
  bool get disablesWholeKey =>
      kind == AiErrorKind.authInvalid || kind == AiErrorKind.insufficientQuota;

  /// True when the specific `(keyId, modelId)` pair should cool down.
  bool get coolsDownPair =>
      kind == AiErrorKind.rateLimited ||
      kind == AiErrorKind.timeout ||
      kind == AiErrorKind.serverError;

  /// True when the model itself does not exist / is unsupported for this route.
  bool get marksModelUnavailable => kind == AiErrorKind.modelNotFound;

  @override
  String toString() => message;
}

class AiRequestTimeoutException extends AiProviderException {
  final Duration timeout;

  const AiRequestTimeoutException({
    required super.message,
    required this.timeout,
    super.providerId,
    super.modelId,
    super.keyId,
  }) : super(kind: AiErrorKind.timeout);
}

abstract final class AiErrorClassifier {
  static AiProviderException fromHttpStatus({
    required int statusCode,
    required String bodyMessage,
    Duration? retryAfter,
    String? providerId,
    String? modelId,
    String? keyId,
  }) {
    final lower = bodyMessage.toLowerCase();
    final AiErrorKind kind;

    if (statusCode == 401 || statusCode == 403) {
      kind = AiErrorKind.authInvalid;
    } else if (statusCode == 408) {
      kind = AiErrorKind.timeout;
    } else if (statusCode == 402 ||
        lower.contains('insufficient_quota') ||
        lower.contains('credit balance') ||
        (statusCode != 400 && statusCode != 422 && lower.contains('billing'))) {
      kind = AiErrorKind.insufficientQuota;
    } else if (statusCode == 429 ||
        lower.contains('rate_limit') ||
        lower.contains('resource_exhausted') ||
        lower.contains('quota exceeded') ||
        lower.contains('too many requests')) {
      kind = AiErrorKind.rateLimited;
    } else if (statusCode == 404 ||
        lower.contains('model_not_found') ||
        lower.contains('model not found') ||
        lower.contains('not supported for generatecontent') ||
        (statusCode != 400 &&
            statusCode != 422 &&
            lower.contains('does not exist'))) {
      kind = AiErrorKind.modelNotFound;
    } else if (statusCode == 0 ||
        lower.contains('failed to fetch') ||
        lower.contains('networkerror') ||
        lower.contains('network error') ||
        lower.contains('xmlhttprequest')) {
      kind = AiErrorKind.networkOrCors;
    } else if (statusCode >= 500) {
      kind = AiErrorKind.serverError;
    } else if (statusCode == 400 || statusCode == 422) {
      kind = AiErrorKind.badRequest;
    } else {
      kind = AiErrorKind.unknown;
    }

    return AiProviderException(
      kind: kind,
      message: bodyMessage,
      statusCode: statusCode,
      retryAfter: retryAfter,
      providerId: providerId,
      modelId: modelId,
      keyId: keyId,
    );
  }

  static bool _hasHttpCode(String lower, int code) {
    return RegExp('(?:\\b(?:http|status|code|error)\\s*[:=]?\\s*|^|\\s)$code\\b')
        .hasMatch(lower);
  }

  static AiProviderException classify(
    Object error, {
    String? providerId,
    String? modelId,
    String? keyId,
  }) {
    if (error is AiProviderException) {
      if ((error.providerId == null && providerId != null) ||
          (error.modelId == null && modelId != null) ||
          (error.keyId == null && keyId != null)) {
        return AiProviderException(
          kind: error.kind,
          message: error.message,
          statusCode: error.statusCode,
          retryAfter: error.retryAfter,
          providerId: error.providerId ?? providerId,
          modelId: error.modelId ?? modelId,
          keyId: error.keyId ?? keyId,
        );
      }
      return error;
    }
    if (error is TimeoutException) {
      return AiProviderException(
        kind: AiErrorKind.timeout,
        message: error.toString(),
        providerId: providerId,
        modelId: modelId,
        keyId: keyId,
      );
    }

    final text = error.toString();
    final lower = text.toLowerCase();

    if (_hasHttpCode(lower, 401) ||
        _hasHttpCode(lower, 403) ||
        lower.contains('api_key_invalid') ||
        lower.contains('invalid api key') ||
        lower.contains('unauthorized') ||
        lower.contains('unauthenticated')) {
      return AiProviderException(
        kind: AiErrorKind.authInvalid,
        message: text,
        providerId: providerId,
        modelId: modelId,
        keyId: keyId,
      );
    }

    if (_hasHttpCode(lower, 402) ||
        lower.contains('insufficient_quota') ||
        lower.contains('credit balance') ||
        lower.contains('billing_not_active')) {
      return AiProviderException(
        kind: AiErrorKind.insufficientQuota,
        message: text,
        providerId: providerId,
        modelId: modelId,
        keyId: keyId,
      );
    }

    if (_hasHttpCode(lower, 429) ||
        lower.contains('resource_exhausted') ||
        lower.contains('quota exceeded') ||
        lower.contains('too many requests') ||
        lower.contains('rate_limit') ||
        lower.contains('rate limit')) {
      return AiProviderException(
        kind: AiErrorKind.rateLimited,
        message: text,
        providerId: providerId,
        modelId: modelId,
        keyId: keyId,
      );
    }

    if (_hasHttpCode(lower, 404) ||
        lower.contains('model_not_found') ||
        lower.contains('model not found') ||
        lower.contains('not supported for generatecontent')) {
      return AiProviderException(
        kind: AiErrorKind.modelNotFound,
        message: text,
        providerId: providerId,
        modelId: modelId,
        keyId: keyId,
      );
    }

    if (_hasHttpCode(lower, 500) ||
        _hasHttpCode(lower, 502) ||
        _hasHttpCode(lower, 503) ||
        _hasHttpCode(lower, 504) ||
        lower.contains('service unavailable') ||
        lower.contains('overloaded')) {
      return AiProviderException(
        kind: AiErrorKind.serverError,
        message: text,
        providerId: providerId,
        modelId: modelId,
        keyId: keyId,
      );
    }

    if (lower.contains('timeout') || lower.contains('timed out')) {
      return AiProviderException(
        kind: AiErrorKind.timeout,
        message: text,
        providerId: providerId,
        modelId: modelId,
        keyId: keyId,
      );
    }

    if (lower.contains('socketexception') ||
        lower.contains('clientexception') ||
        lower.contains('connection refused') ||
        lower.contains('connection reset') ||
        lower.contains('connection closed') ||
        lower.contains('failed to fetch') ||
        lower.contains('networkerror') ||
        lower.contains('network error') ||
        lower.contains('xmlhttprequest') ||
        lower.contains('failed host lookup')) {
      return AiProviderException(
        kind: AiErrorKind.networkOrCors,
        message: text,
        providerId: providerId,
        modelId: modelId,
        keyId: keyId,
      );
    }

    return AiProviderException(
      kind: AiErrorKind.unknown,
      message: text,
      providerId: providerId,
      modelId: modelId,
      keyId: keyId,
    );
  }

  static Duration? parseRetryAfter(String? headerValue) {
    if (headerValue == null || headerValue.trim().isEmpty) return null;
    final trimmed = headerValue.trim();
    final seconds = int.tryParse(trimmed);
    if (seconds != null && seconds >= 0) {
      return Duration(seconds: seconds.clamp(0, 900));
    }
    final parsedDate = DateTime.tryParse(trimmed);
    if (parsedDate != null) {
      final diff = parsedDate.difference(DateTime.now().toUtc());
      if (diff <= Duration.zero) return Duration.zero;
      return Duration(seconds: diff.inSeconds.clamp(0, 900));
    }
    return null;
  }

  static final List<RegExp> _secretPatterns = <RegExp>[
    RegExp(r'\bAIza[0-9A-Za-z_\-]{12,}'),
    RegExp(r'\bAQ\.[0-9A-Za-z_\-\.]{10,}'),
    RegExp(r'\bsk-[0-9A-Za-z_\-]{12,}'),
    RegExp(r'\bcsk-[0-9A-Za-z_\-]{12,}'),
    RegExp(r'\bnvapi-[0-9A-Za-z_\-]{12,}'),
    RegExp(r'\bgsk_[0-9A-Za-z_\-]{12,}'),
    RegExp(r'\bxai-[0-9A-Za-z_\-]{12,}'),
    RegExp(r'\bpplx-[0-9A-Za-z_\-]{12,}'),
    RegExp(r'\bhf_[0-9A-Za-z_\-]{12,}'),
    RegExp(r'\bgh[pousr]_[0-9A-Za-z]{16,}'),
    RegExp(r'\bgithub_pat_[0-9A-Za-z_]{16,}'),
    RegExp(r'\balpha_[0-9A-Za-z_\-]{16,}'),
    RegExp(r'Bearer\s+[0-9A-Za-z_\-\.=]{10,}', caseSensitive: false),
  ];

  static final RegExp _secretParamPattern = RegExp(
    r'((?:api_?key|x-goog-api-key|access_?token|auth_?token|authorization|key|token)["' "'" r']?\s*[:=]\s*["' "'" r']?)[^\s&"' "'" r';,}]+',
    caseSensitive: false,
  );

  /// Scrubs API keys, Bearer tokens, and secret query/JSON parameters before
  /// persisting error payloads or writing debug logs.
  static String redactSecrets(String raw) {
    var out = raw;
    for (final pattern in _secretPatterns) {
      out = out.replaceAll(pattern, '[REDACTED]');
    }
    return out.replaceAllMapped(
      _secretParamPattern,
      (m) => '${m.group(1)}[REDACTED]',
    );
  }

  /// Converts any runtime error into a localized, user-friendly [AiErrorPayload].
  static AiErrorPayload toFriendlyPayload(
    Object error, {
    String? providerId,
    String? modelId,
  }) {
    final classified = classify(
      error,
      providerId: providerId,
      modelId: modelId,
    );
    final code = classified.statusCode;
    final codeSuffix = code != null ? ' ($code)' : '';

    final (titleVi, titleEn, hintVi, hintEn) = switch (classified.kind) {
      AiErrorKind.rateLimited => (
        'Đã vượt giới hạn lượt gọi${code != null ? codeSuffix : ' (429)'}',
        'Rate limit reached${code != null ? codeSuffix : ' (429)'}',
        'Chờ một lúc rồi thử lại, hoặc đổi sang model/key khác.',
        'Wait a moment and retry, or switch to another model or API key.',
      ),
      AiErrorKind.authInvalid => (
        'API key không hợp lệ hoặc bị từ chối$codeSuffix',
        'Invalid or unauthorized API key$codeSuffix',
        'Kiểm tra lại API key trong Cài đặt hoặc đổi nhà cung cấp khác.',
        'Verify your API key in Settings or switch to another provider.',
      ),
      AiErrorKind.insufficientQuota => (
        'Tài khoản đã hết hạn mức hoặc tín dụng${code != null ? codeSuffix : ' (402)'}',
        'Insufficient quota or billing credits${code != null ? codeSuffix : ' (402)'}',
        'Đổi sang key/model miễn phí hoặc kiểm tra số dư tài khoản.',
        'Switch to a free model/key or review your provider billing.',
      ),
      AiErrorKind.modelNotFound => (
        'Model không tồn tại hoặc chưa được hỗ trợ${code != null ? codeSuffix : ' (404)'}',
        'Model not found or unsupported${code != null ? codeSuffix : ' (404)'}',
        'Chọn một model khả dụng khác từ danh sách.',
        'Choose a different available model from the selector.',
      ),
      AiErrorKind.serverError => (
        'Máy chủ AI đang gặp sự cố$codeSuffix',
        'Provider server error$codeSuffix',
        'Lỗi phía nhà cung cấp. Hãy thử lại sau giây lát hoặc đổi model.',
        'The provider returned a temporary error. Retry shortly or switch models.',
      ),
      AiErrorKind.timeout => (
        'Hết thời gian chờ phản hồi',
        'Request timed out',
        'Model phản hồi quá chậm. Hãy thử lại hoặc chọn model nhanh hơn.',
        'The model took too long to respond. Retry or pick a faster model.',
      ),
      AiErrorKind.networkOrCors => (
        'Lỗi kết nối mạng hoặc CORS',
        'Network or CORS error',
        'Kiểm tra kết nối internet, Base URL hoặc chính sách CORS trên Web.',
        'Check your internet connection, Base URL, or browser CORS rules.',
      ),
      AiErrorKind.badRequest => (
        'Yêu cầu không hợp lệ$codeSuffix',
        'Invalid request$codeSuffix',
        'Kiểm tra độ dài ngữ cảnh, định dạng tệp đính kèm hoặc tham số AI.',
        'Check prompt length, attachment format, or AI generation parameters.',
      ),
      AiErrorKind.cancelled => (
        'Đã dừng tạo phản hồi',
        'Generation stopped',
        'Bạn có thể gửi lại hoặc chỉnh sửa prompt bất cứ lúc nào.',
        'You can retry or edit your prompt at any time.',
      ),
      AiErrorKind.unknown => (
        'Không thể tạo phản hồi$codeSuffix',
        'Unable to generate response$codeSuffix',
        'Thử gửi lại hoặc đổi sang model khác.',
        'Retry your request or switch to another model.',
      ),
    };

    return AiErrorPayload(
      kind: classified.kind,
      statusCode: code,
      titleVi: titleVi,
      titleEn: titleEn,
      hintVi: hintVi,
      hintEn: hintEn,
      technicalDetail: redactSecrets(classified.message),
      providerId: classified.providerId ?? providerId,
      modelId: classified.modelId ?? modelId,
    );
  }
}

/// Structured, persisted representation of a failed assistant response so the
/// UI can render a friendly error card instead of raw stack/JSON text.
class AiErrorPayload {
  static const String marker = '[[ALPHA_API_ERROR]]';

  final AiErrorKind kind;
  final int? statusCode;
  final String titleVi;
  final String titleEn;
  final String hintVi;
  final String hintEn;
  final String technicalDetail;
  final String? providerId;
  final String? modelId;

  const AiErrorPayload({
    required this.kind,
    this.statusCode,
    required this.titleVi,
    required this.titleEn,
    required this.hintVi,
    required this.hintEn,
    required this.technicalDetail,
    this.providerId,
    this.modelId,
  });

  String title({required bool isVi}) => isVi ? titleVi : titleEn;

  String hint({required bool isVi}) => isVi ? hintVi : hintEn;

  String encode() => '$marker${jsonEncode(toMap())}';

  Map<String, dynamic> toMap() => {
    'kind': kind.name,
    'statusCode': statusCode,
    'titleVi': titleVi,
    'titleEn': titleEn,
    'hintVi': hintVi,
    'hintEn': hintEn,
    'technicalDetail': technicalDetail,
    'providerId': providerId,
    'modelId': modelId,
  };

  static bool isErrorContent(String content) =>
      content.startsWith(marker);

  static AiErrorPayload? tryParse(String content) {
    if (content.startsWith(marker)) {
      try {
        final rawJson = content.substring(marker.length);
        final decoded = jsonDecode(rawJson);
        if (decoded is Map<String, dynamic>) {
          final kindName = decoded['kind']?.toString();
          final kind = AiErrorKind.values.firstWhere(
            (k) => k.name == kindName,
            orElse: () => AiErrorKind.unknown,
          );
          return AiErrorPayload(
            kind: kind,
            statusCode: (decoded['statusCode'] as num?)?.toInt(),
            titleVi: (decoded['titleVi'] ?? 'Không thể tạo phản hồi').toString(),
            titleEn: (decoded['titleEn'] ?? 'Unable to generate response')
                .toString(),
            hintVi: (decoded['hintVi'] ?? 'Thử lại hoặc đổi model khác.')
                .toString(),
            hintEn: (decoded['hintEn'] ?? 'Retry or switch to another model.')
                .toString(),
            technicalDetail: (decoded['technicalDetail'] ?? '').toString(),
            providerId: decoded['providerId'] as String?,
            modelId: decoded['modelId'] as String?,
          );
        }
      } catch (_) {
        // Fall through to legacy error detection.
      }
    }

    // Legacy persisted chat messages that began with "Error:" or "Lỗi:".
    if (content.startsWith('Error: ') || content.startsWith('Lỗi: ')) {
      final raw = content.replaceFirst(RegExp(r'^(Error|Lỗi):\s*'), '');
      return AiErrorClassifier.toFriendlyPayload(raw);
    }

    return null;
  }
}
