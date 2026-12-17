import 'dart:async';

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
    AiErrorKind.serverError => true,
    AiErrorKind.badRequest ||
    AiErrorKind.networkOrCors ||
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
    } else if (statusCode == 402 ||
        lower.contains('insufficient_quota') ||
        lower.contains('credit balance') ||
        lower.contains('billing')) {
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
        lower.contains('does not exist') ||
        lower.contains('not supported for generatecontent')) {
      kind = AiErrorKind.modelNotFound;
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

  static AiProviderException classify(
    Object error, {
    String? providerId,
    String? modelId,
    String? keyId,
  }) {
    if (error is AiProviderException) return error;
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

    if (lower.contains('401') ||
        lower.contains('403') ||
        lower.contains('api_key_invalid') ||
        lower.contains('invalid api key') ||
        lower.contains('unauthorized')) {
      return AiProviderException(
        kind: AiErrorKind.authInvalid,
        message: text,
        providerId: providerId,
        modelId: modelId,
        keyId: keyId,
      );
    }

    if (lower.contains('402') ||
        lower.contains('insufficient_quota') ||
        lower.contains('billing')) {
      return AiProviderException(
        kind: AiErrorKind.insufficientQuota,
        message: text,
        providerId: providerId,
        modelId: modelId,
        keyId: keyId,
      );
    }

    if (lower.contains('429') ||
        lower.contains('resource_exhausted') ||
        lower.contains('quota exceeded') ||
        lower.contains('rate_limit')) {
      return AiProviderException(
        kind: AiErrorKind.rateLimited,
        message: text,
        providerId: providerId,
        modelId: modelId,
        keyId: keyId,
      );
    }

    if (lower.contains('404') ||
        lower.contains('model not found') ||
        lower.contains('not found') ||
        lower.contains('not supported')) {
      return AiProviderException(
        kind: AiErrorKind.modelNotFound,
        message: text,
        providerId: providerId,
        modelId: modelId,
        keyId: keyId,
      );
    }

    if (lower.contains('500') ||
        lower.contains('502') ||
        lower.contains('503') ||
        lower.contains('504') ||
        lower.contains('unavailable') ||
        lower.contains('overloaded')) {
      return AiProviderException(
        kind: AiErrorKind.serverError,
        message: text,
        providerId: providerId,
        modelId: modelId,
        keyId: keyId,
      );
    }

    if (lower.contains('timeout')) {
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
        lower.contains('connection') ||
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
    final seconds = int.tryParse(headerValue.trim());
    if (seconds != null && seconds >= 0) {
      return Duration(seconds: seconds);
    }
    return null;
  }
}
