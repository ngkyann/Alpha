import 'package:file_picker/file_picker.dart';
import 'package:uuid/uuid.dart';

import '../../models/attachment.dart';
import 'file_extractor.dart';
import 'models/extracted_file.dart';

class ProcessedAttachment {
  final Attachment attachment;
  final ExtractedFile extractedFile;

  const ProcessedAttachment({
    required this.attachment,
    required this.extractedFile,
  });

  bool get isImage => extractedFile.isImage;

  bool get hasText => extractedFile.hasText;

  bool get hasBytes => extractedFile.hasBytes;

  String? get text => extractedFile.text;

  List<int>? get bytes => extractedFile.bytes;

  String get mimeType => extractedFile.mimeType;

  String get fileName => extractedFile.fileName;
}

class AttachmentService {
  AttachmentService({FileExtractor? fileExtractor})
    : _fileExtractor = fileExtractor ?? FileExtractor();

  final FileExtractor _fileExtractor;

  final Uuid _uuid = const Uuid();

  /// Xử lý danh sách file được chọn từ FilePicker.
  Future<List<ProcessedAttachment>> processFiles(
    List<PlatformFile> files,
  ) async {
    final results = <ProcessedAttachment>[];

    for (final file in files) {
      results.add(await processFile(file));
    }

    return results;
  }

  /// Xử lý một file.
  Future<ProcessedAttachment> processFile(PlatformFile file) async {
    final filePath = file.path;

    if (filePath == null || filePath.isEmpty) {
      throw FileExtractionException(
        'Không thể truy cập đường dẫn file "${file.name}".',
      );
    }

    final extracted = await _fileExtractor.extract(filePath);

    final attachment = Attachment(
      id: _uuid.v4(),
      name: extracted.fileName,
      path: filePath,
      type: _getAttachmentType(extracted),
      mimeType: extracted.mimeType,
      size: extracted.size,
    );

    return ProcessedAttachment(
      attachment: attachment,
      extractedFile: extracted,
    );
  }

  /// Xác định loại tệp dùng cho giao diện và lưu trữ.
  AttachmentType _getAttachmentType(ExtractedFile file) {
    if (file.isImage) {
      return AttachmentType.image;
    }

    if (file.isText ||
        file.isDocument ||
        file.isSpreadsheet ||
        file.isPresentation ||
        file.isPdf) {
      return AttachmentType.document;
    }

    return AttachmentType.file;
  }

  /// Tạo nội dung văn bản từ các tài liệu để đưa vào prompt AI.
  String buildTextContext(List<ProcessedAttachment> attachments) {
    final buffer = StringBuffer();

    for (final item in attachments) {
      final file = item.extractedFile;

      if (!file.hasText) continue;

      buffer
        ..writeln()
        ..writeln('--- Tệp: ${file.fileName} ---')
        ..writeln(file.text);

      if (file.hasWarning) {
        buffer.writeln('Cảnh báo: ${file.warning}');
      }

      buffer.writeln('--- Kết thúc tệp ---');
    }

    return buffer.toString().trim();
  }

  /// Lấy danh sách dữ liệu ảnh để chuyển cho AI.
  List<ExtractedFile> getImageFiles(List<ProcessedAttachment> attachments) {
    return attachments
        .where((item) => item.isImage && item.hasBytes)
        .map((item) => item.extractedFile)
        .toList(growable: false);
  }
}
