import 'package:file_picker/file_picker.dart';
import 'package:uuid/uuid.dart';

import '../../models/attachment.dart';
import 'file_extractor.dart';
import 'models/extracted_file.dart';
import 'attachment_storage_service.dart';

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
  AttachmentService({
    FileExtractor? fileExtractor,
    AttachmentStorageService? storageService,
  }) : _fileExtractor = fileExtractor ?? FileExtractor(),
       _storageService = storageService ?? AttachmentStorageService();

  final FileExtractor _fileExtractor;
  final AttachmentStorageService _storageService;
  final Uuid _uuid = const Uuid();

  Future<List<ProcessedAttachment>> processFiles(
    List<PlatformFile> files,
  ) async {
    final results = <ProcessedAttachment>[];
    for (final file in files) {
      results.add(await processFile(file));
    }
    return results;
  }

  Future<ProcessedAttachment> processFile(PlatformFile file) async {
    final filePath = file.path;
    if (filePath == null || filePath.isEmpty) {
      throw FileExtractionException(
        'Không thể truy cập đường dẫn file "${file.name}".',
      );
    }

    // Đọc/kiểm tra file nguồn trước khi sao chép vào vùng lưu trữ riêng.
    final extracted = await _fileExtractor.extract(filePath);
    final attachmentId = _uuid.v4();
    final storedPath = await _storageService.saveFile(
      sourcePath: filePath,
      attachmentId: attachmentId,
      fileName: extracted.fileName,
    );

    final attachment = Attachment(
      id: attachmentId,
      name: extracted.fileName,
      path: storedPath,
      type: _getAttachmentType(extracted),
      mimeType: extracted.mimeType,
      size: extracted.size,
    );

    return ProcessedAttachment(
      attachment: attachment,
      extractedFile: extracted,
    );
  }

  AttachmentType _getAttachmentType(ExtractedFile file) {
    if (file.isImage) return AttachmentType.image;
    if (file.isText ||
        file.isDocument ||
        file.isSpreadsheet ||
        file.isPresentation ||
        file.isPdf) {
      return AttachmentType.document;
    }
    return AttachmentType.file;
  }

  String buildTextContext(List<ProcessedAttachment> attachments) {
    final buffer = StringBuffer();
    for (final item in attachments) {
      final file = item.extractedFile;
      if (!file.hasText) continue;
      buffer
        ..writeln()
        ..writeln('--- Tệp: ${file.fileName} ---')
        ..writeln(file.text);
      if (file.hasWarning) buffer.writeln('Cảnh báo: ${file.warning}');
      buffer.writeln('--- Kết thúc tệp ---');
    }
    return buffer.toString().trim();
  }

  List<ExtractedFile> getImageFiles(List<ProcessedAttachment> attachments) {
    return attachments
        .where((item) => item.isImage && item.hasBytes)
        .map((item) => item.extractedFile)
        .toList(growable: false);
  }
}
