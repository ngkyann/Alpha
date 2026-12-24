import 'dart:async';

import 'package:alpha/core/constants.dart';
import 'package:alpha/models/ai_generation_config.dart';
import 'package:alpha/services/ai_exceptions.dart';
import 'package:alpha/services/typing_smoother.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('FR-2.4: resolveFirstChunkTimeout picks correct tier across models and flags', () {
    // Fast / Lite / Flash -> 15s
    expect(
      AiConstants.resolveFirstChunkTimeout(modelId: 'gemini-3.5-flash-lite'),
      const Duration(seconds: 15),
    );
    expect(
      AiConstants.resolveFirstChunkTimeout(modelId: 'gpt-4o-mini'),
      const Duration(seconds: 15),
    );
    expect(
      AiConstants.resolveFirstChunkTimeout(modelId: 'claude-3-5-haiku'),
      const Duration(seconds: 15),
    );

    // Standard chat -> 30s
    expect(
      AiConstants.resolveFirstChunkTimeout(modelId: 'gpt-4o'),
      const Duration(seconds: 30),
    );
    // Word boundary check: "proton-chat" must not match "pro".
    expect(
      AiConstants.resolveFirstChunkTimeout(modelId: 'proton-chat'),
      const Duration(seconds: 30),
    );

    // Reasoning / Large -> 75s (must beat fast tokens like "mini" in o3-mini)
    expect(
      AiConstants.resolveFirstChunkTimeout(modelId: 'deepseek-r1'),
      const Duration(seconds: 75),
    );
    expect(
      AiConstants.resolveFirstChunkTimeout(modelId: 'o3-mini'),
      const Duration(seconds: 75),
    );
    expect(
      AiConstants.resolveFirstChunkTimeout(modelId: 'gemini-2.5-pro'),
      const Duration(seconds: 75),
    );
    expect(
      AiConstants.resolveFirstChunkTimeout(modelId: 'meta/llama-3.3-70b-instruct'),
      const Duration(seconds: 75),
    );

    // Reasoning mode toggle -> >= 90s
    expect(
      AiConstants.resolveFirstChunkTimeout(
        modelId: 'gemini-3.5-flash-lite',
        generationConfig: const AiGenerationConfig(reasoningMode: true),
      ),
      const Duration(seconds: 90),
    );

    // Web search toggle -> +15s on cloud
    expect(
      AiConstants.resolveFirstChunkTimeout(
        modelId: 'gpt-4o',
        generationConfig: const AiGenerationConfig(webSearchMode: true),
      ),
      const Duration(seconds: 45),
    );
    expect(
      AiConstants.resolveFirstChunkTimeout(
        modelId: 'gpt-4o',
        generationConfig: const AiGenerationConfig(
          reasoningMode: true,
          webSearchMode: true,
        ),
      ),
      const Duration(seconds: 105),
    );

    // Local / Ollama -> 120s flat
    expect(
      AiConstants.resolveFirstChunkTimeout(
        modelId: LocalAiConstants.modelName,
        isLocal: true,
        generationConfig: const AiGenerationConfig(webSearchMode: true),
      ),
      const Duration(seconds: 120),
    );
    expect(
      AiConstants.resolveFirstChunkTimeout(
        modelId: 'llama3.2',
        providerId: 'ollama',
      ),
      const Duration(seconds: 120),
    );
  });

  test('FR-2.3: AiErrorPayload encodes, decodes, classifies statuses, and parses legacy errors', () {
    final cases = <(Object, AiErrorKind, String)>[
      (
        AiErrorClassifier.fromHttpStatus(statusCode: 429, bodyMessage: 'HTTP 429: too many'),
        AiErrorKind.rateLimited,
        '429',
      ),
      (
        AiErrorClassifier.fromHttpStatus(statusCode: 401, bodyMessage: 'HTTP 401: bad key'),
        AiErrorKind.authInvalid,
        '401',
      ),
      (
        AiErrorClassifier.fromHttpStatus(statusCode: 402, bodyMessage: 'HTTP 402: billing'),
        AiErrorKind.insufficientQuota,
        '402',
      ),
      (
        AiErrorClassifier.fromHttpStatus(statusCode: 404, bodyMessage: 'HTTP 404: missing'),
        AiErrorKind.modelNotFound,
        '404',
      ),
      (
        AiErrorClassifier.fromHttpStatus(statusCode: 503, bodyMessage: 'HTTP 503: down'),
        AiErrorKind.serverError,
        '503',
      ),
      (
        TimeoutException('Timed out after 30s'),
        AiErrorKind.timeout,
        'timed out',
      ),
      (
        Exception('SocketException: Failed host lookup'),
        AiErrorKind.networkOrCors,
        'Network',
      ),
    ];

    for (final (err, expectedKind, token) in cases) {
      final payload = AiErrorClassifier.toFriendlyPayload(
        err,
        providerId: 'openai',
        modelId: 'gpt-4o',
      );
      expect(payload.kind, expectedKind);
      expect(
        payload.title(isVi: false).toLowerCase(),
        contains(token.toLowerCase()),
      );

      final encoded = payload.encode();
      expect(AiErrorPayload.isErrorContent(encoded), isTrue);

      final decoded = AiErrorPayload.tryParse(encoded);
      expect(decoded, isNotNull);
      expect(decoded!.kind, expectedKind);
      expect(decoded.providerId, 'openai');
      expect(decoded.modelId, 'gpt-4o');
    }

    // Legacy raw error prefix fallback.
    final legacy = AiErrorPayload.tryParse('Error: HTTP 429 rate_limit');
    expect(legacy, isNotNull);
    expect(legacy!.kind, AiErrorKind.rateLimited);

    // Normal text must never be misread as an error card.
    expect(AiErrorPayload.tryParse('Hello world!'), isNull);
    expect(AiErrorPayload.isErrorContent('Hello world!'), isFalse);
  });

  test('FR-2.2: TypingSmoother preserves Vietnamese combining marks and emoji ZWJ clusters', () {
    final smoother = TypingSmoother();
    // Includes decomposed Vietnamese "ế" and multi-codepoint family ZWJ emoji.
    const sample = 'Tie\u0302\u0301ng Vie\u0323\u0302t 👨‍👩‍👧‍👦 🚀';
    final expectedClusters = sample.characters.toList();

    smoother.append('Tie');
    smoother.append('\u0302\u0301ng Vie\u0323\u0302t 👨‍👩‍👧‍👦 🚀');

    final emitted = <String>[];
    while (smoother.isNotEmpty) {
      emitted.add(smoother.popNextSlice());
    }

    expect(emitted.join(), sample);
    // Every emitted grapheme must match complete original clusters.
    expect(emitted.join().characters.toList(), expectedClusters);
    // Short text steps gently by 1 grapheme per tick.
    expect(TypingSmoother.computeStepSize(10), 1);
    expect(TypingSmoother.computeStepSize(50), 2);
    expect(TypingSmoother.computeStepSize(150), 4);
    expect(TypingSmoother.computeStepSize(350), 8);
    expect(TypingSmoother.computeStepSize(1200), greaterThanOrEqualTo(12));
  });
}
