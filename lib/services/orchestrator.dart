import 'dart:convert';
import 'local_ai_service.dart';
import 'atl_service.dart';
import 'package:flutter/foundation.dart';

class Orchestrator {
  final LocalAiService _localAi;

  Orchestrator(this._localAi);

  /// Phân tích Input của User, trả về danh sách các tag được áp dụng
  Future<List<String>> analyzeInput(String userInput) async {
    if (!_localAi.isReady) return []; // Nếu AI Local chưa load xong, bỏ qua

    final atlData = await AtlService().getLocalAtl();
    final rules = atlData['rules'] ?? '';

    // 1. Tạo Prompt cho Orchestrator
    final prompt = '''
Bạn là một bộ điều phối (Orchestrator) của hệ thống AI Tag Language (ATL).
Nhiệm vụ của bạn là đọc câu lệnh của người dùng và bộ quy tắc ATL dưới đây.
Hãy xác định xem người dùng đang muốn áp dụng những Tag nào (ví dụ: result, list, file:csv).
Nếu người dùng gõ sai chính tả hoặc dùng từ đồng nghĩa, hãy tự động ánh xạ sang Tag đúng trong quy tắc.

## Bộ quy tắc ATL:
$rules

## Câu lệnh của người dùng:
"$userInput"

## Yêu cầu đầu ra:
CHỈ TRẢ VỀ MỘT MẢNG JSON HỢP LỆ chứa tên các Tag cần áp dụng. Nếu không có tag nào, trả về mảng rỗng [].
Ví dụ: ["result", "list"]
KHÔNG giải thích, KHÔNG viết code block, KHÔNG thêm bất kỳ văn bản nào khác ngoài JSON.
''';

    // 2. Gọi AI Local (Qwen3)
    final response = await _localAi.generateResponse(prompt);

    // 3. Phân tích JSON trả về
    try {
      // Làm sạch chuỗi (đề phòng AI sinh ra code block ```json)
      final cleanJson =
          response.replaceAll('```json', '').replaceAll('```', '').trim();

      final decoded = jsonDecode(cleanJson);

      if (decoded is! List) return [];

      return decoded.whereType<String>().toList();
    } catch (e) {
      debugPrint('Orchestrator parse lỗi: $e');
      debugPrint('Phản hồi gốc: $response');
      return []; // Lỗi thì trả về rỗng, chat bình thường
    }
  }
}
