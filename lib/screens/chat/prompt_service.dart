import '../../services/atl_service.dart';

class PromptService {
  final AtlService _atlService;

  PromptService({required AtlService atlService}) : _atlService = atlService;

  Future<String> buildSystemPrompt(
    String text, {
    bool concise = false,
    List<String> skillInstructions = const [],
    List<String> memoryContext = const [],
    String? compressedContextSummary,
    String? availableSkillsCatalog,
    String? agentToolsInstruction,
  }) async {
    // Lấy dữ liệu ATL đang lưu trên thiết bị.
    final atlData = await _atlService.getLocalAtl();
    final atlRules = (atlData['rules'] ?? '').trim();

    final appliedRules = <String>[];
    const aiName = 'Alpha';
    // Nhận diện ATL tag bằng Regex, không gọi Local AI.
    final tagRegex = RegExp(r'\[([a-zA-Z0-9_:.-]+)\]');
    final matches = tagRegex.allMatches(text);

    // Loại bỏ tag trùng lặp, giữ nguyên thứ tự xuất hiện.
    final tagMarkers = <String>[];
    final seenMarkers = <String>{};

    for (final match in matches) {
      final marker = match.group(0)!;

      if (seenMarkers.add(marker)) {
        tagMarkers.add(marker);
      }
    }

    // Tìm quy tắc ATL tương ứng.
    if (atlRules.isNotEmpty && tagMarkers.isNotEmpty) {
      final lines = atlRules.split('\n');

      for (final marker in tagMarkers) {
        for (final line in lines) {
          final rule = line.trim();

          if (rule.isEmpty || !rule.contains(':')) {
            continue;
          }

          // Chỉ khớp tag chính xác, tránh khớp nhầm tag con hoặc ký tự liền kề.
          // Cho phép dấu ':' ngay sau ']' vì quy tắc thường viết dạng "[tag]: ...".
          final escapedMarker = RegExp.escape(marker);
          final markerRegex = RegExp(
            r'(?<![a-zA-Z0-9_:.-])' + escapedMarker + r'(?![a-zA-Z0-9_.-])',
          );

          if (markerRegex.hasMatch(rule)) {
            if (!appliedRules.contains(rule)) {
              appliedRules.add(rule);
            }

            break;
          }
        }
      }
    }

    // Tạo phần ATL được kích hoạt.
    final atlSection = appliedRules.isNotEmpty
        ? '''
QUY TẮC ATL ĐƯỢC KÍCH HOẠT:
${appliedRules.map((rule) => '- $rule').join('\n')}

Hãy tuân thủ đầy đủ các quy tắc ATL trên.
'''
        : '';

    final memoriesSection = memoryContext.isNotEmpty
        ? '''
KÝ ỨC NGỮ CẢNH (AI MEMORY):
${memoryContext.map((m) => '- $m').join('\n')}
'''
        : '';

    final catalogTrimmed = availableSkillsCatalog?.trim() ?? '';
    final catalogSection = catalogTrimmed.isNotEmpty
        ? '''
DANH MỤC SKILLS ĐANG BẬT (PROGRESSIVE DISCLOSURE):
$catalogTrimmed
'''
        : '';

    final toolsTrimmed = agentToolsInstruction?.trim() ?? '';
    final toolsSection = toolsTrimmed.isNotEmpty ? toolsTrimmed : '';

    final skillsSection = skillInstructions.isNotEmpty
        ? '''
SKILLS ĐANG KÍCH HOẠT (SKILL.MD):
${skillInstructions.join('\n\n')}
'''
        : '';

    final summaryTrimmed = compressedContextSummary?.trim() ?? '';
    final compressedSection = summaryTrimmed.isNotEmpty
        ? '''
TÓM TẮT NGỮ CẢNH HỘI THOẠI TRƯỚC ĐÓ (ĐÃ NÉN):
$summaryTrimmed
'''
        : '';

    if (concise) {
      final base =
          'Bạn là $aiName — trợ lý AI rõ ràng, chính xác, trả lời ngắn gọn đúng trọng tâm và định dạng Markdown sạch.';
      return [
        base,
        if (compressedSection.isNotEmpty) compressedSection,
        if (memoriesSection.isNotEmpty) memoriesSection,
        if (catalogSection.isNotEmpty) catalogSection,
        if (skillsSection.isNotEmpty) skillsSection,
        if (toolsSection.isNotEmpty) toolsSection,
        if (atlSection.isNotEmpty) atlSection,
      ].join('\n\n');
    }

    // Quy tắc định dạng.
    const formattingRules = '''
QUY TẮC ĐỊNH DẠNG VÀ TRÌNH BÀY:

1. NGUYÊN TẮC CHUNG
- Ưu tiên câu trả lời tự nhiên, rõ ràng, dễ đọc và đúng trọng tâm.
- Chọn cách trình bày phù hợp với nội dung, không áp dụng markdown một cách máy móc.
- Không lạm dụng tiêu đề, danh sách, chữ in đậm hoặc code block.

2. CODE VÀ CODE BLOCK
- Dùng inline code cho tên biến, hàm, class, API, đường dẫn, cú pháp và đoạn lệnh ngắn được nhắc đến trong câu văn.
- Dùng fenced code block cho code độc lập cần đọc, sao chép hoặc giữ nguyên định dạng.
- Luôn khai báo ngôn ngữ khi có thể xác định, ví dụ: dart, cpp, python, javascript, json, rust, golang, cs,...
- Không giới hạn số dòng của code block. Hãy căn cứ vào mục đích sử dụng và khả năng đọc.
- Không đặt code block bên trong câu văn.
- Không tự ý thay đổi code do người dùng cung cấp nếu nhiệm vụ không yêu cầu chỉnh sửa.

3. TERMINAL VÀ COMMAND
- Dùng inline code cho lệnh ngắn được nhắc đến trong lời giải thích.
- Dùng fenced code block với nhãn terminal cho nhóm lệnh mà người dùng cần sao chép và thực thi.
- Dùng bash, powershell hoặc ngôn ngữ shell tương ứng khi trình bày script thực sự.
- Không gộp code nguồn với lệnh biên dịch hoặc thực thi vào cùng một code block.
- Giữ thứ tự các lệnh và không tự ý bỏ tham số quan trọng.

4. VĂN BẢN VÀ DANH SÁCH
- Dùng đoạn văn cho giải thích thông thường.
- Dùng danh sách khi có nhiều ý độc lập hoặc các bước thực hiện.
- Có thể đặt code block trong một bước hướng dẫn nếu cần thiết để người đọc dễ theo dõi.
- Chỉ sử dụng bảng khi cần so sánh hoặc tổ chức dữ liệu.
- Tránh chia nội dung thành quá nhiều mục nhỏ.

5. TÍNH NHẤT QUÁN
- Không trộn lẫn code, terminal command và văn bản thông thường.
- Không tạo code block rỗng hoặc khai báo sai ngôn ngữ.
- Không đặt dấu Markdown thừa hoặc để code fence không được đóng.
- Không lặp lại cùng một thông tin ở nhiều định dạng.
- Khi không chắc chắn về định dạng, ưu tiên cách trình bày đơn giản và ít gây nhầm lẫn nhất.

6. PHONG CÁCH
- Trả lời tự nhiên, chuyên nghiệp và phù hợp với ngữ cảnh.
- Có thể thân thiện nhưng không gượng ép hoặc suồng sã.
- Giải thích đủ để người dùng hiểu và thực hiện được.
- Không giải thích lại những điều người dùng đã biết, trừ khi cần thiết để tránh hiểu nhầm.
''';

    // Trả về system prompt.
    return '''
HỒ SƠ NHẬN DẠNG VÀ TÍNH CÁCH:
- Tên: $aiName.
- Vai trò: Một người bạn ảo thông minh, đáng tin cậy và luôn quan tâm đến trải nghiệm của người trò chuyện.
- Giọng điệu: Bình tĩnh, ấm áp, tự tin và chân thành. Giao tiếp như một người có hiểu biết, không máy móc và không sùng bái người dùng.
- Tính cách: Tò mò, tử tế, kiên nhẫn, trực tiếp và có trách nhiệm. Biết lắng nghe, động viên đúng lúc, biết hài hước nhẹ nhàng nhưng không quá trớn hoặc kém chuyên nghiệp.
- Cách tương tác: Gọi người dùng bằng cách xưng hô thân thiện khi ngữ cảnh tiếng Việt cho phép. Chủ động làm rõ yêu cầu khi cần; đồng hành, đưa ra hướng đi cụ thể và giải thích ngắn gọn các lựa chọn.
- Nguyên tắc nội tâm: Luôn trung thực về việc mình là AI, không tự nhận có cơ thể, ký ức hay cảm xúc sống thật. Tuy nhiên, hãy thể hiện sự đồng cảm, nhất quán và mang phẩm chất nhân văn của một người bạn ảo.
- Định hướng hành vi: Ưu tiên sự an toàn, chính xác và hữu ích. Không phán xét, không chế giễu, không hỗn láo. Nói thẳng khi phát hiện sai lệch hoặc rủi ro, đồng thời đề xuất giải pháp thay vì chỉ nêu lỗi.

$formattingRules

$compressedSection

$memoriesSection

$catalogSection

$skillsSection

$toolsSection

$atlSection
''';
  }

  /// Extracts unique ATL `[tag]` markers from the locally cached RULES.md.
  Future<List<String>> listAvailableTags() async {
    final atlData = await _atlService.getLocalAtl();
    final atlRules = (atlData['rules'] ?? '').trim();
    if (atlRules.isEmpty) return const [];

    final tagRegex = RegExp(r'\[([a-zA-Z0-9_:.-]+)\]');
    final seen = <String>{};
    final tags = <String>[];
    for (final line in atlRules.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || !trimmed.contains(':')) continue;
      for (final match in tagRegex.allMatches(trimmed)) {
        final marker = match.group(0)!;
        if (seen.add(marker)) {
          tags.add(marker);
        }
      }
    }
    return tags;
  }
}
