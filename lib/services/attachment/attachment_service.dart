import 'package:uuid/uuid.dart';

import '../../models/attachment.dart';
import 'models/attachment_input.dart';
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

  /// Processes selected files sequentially to avoid loading many large files
  /// into memory at the same time. Both file-picker and gallery inputs use this
  /// same path after being normalized to [AttachmentInput].
  Future<List<ProcessedAttachment>> processFiles(
    List<AttachmentInput> files, {
    bool retainBinaryData = true,
  }) async {
    final results = <ProcessedAttachment>[];
    try {
      for (final file in files) {
        results.add(
          await processFile(file, retainBinaryData: retainBinaryData),
        );
      }
      return results;
    } catch (_) {
      await deleteProcessedFiles(results);
      rethrow;
    }
  }

  /// Removes managed copies that have not yet been committed to chat history.
  Future<void> deleteProcessedFiles(
    List<ProcessedAttachment> processedFiles,
  ) async {
    for (final item in processedFiles) {
      try {
        await _storageService.deleteManagedFile(item.attachment.path);
      } catch (_) {
        // Cleanup is best-effort and must not hide the original send failure.
      }
    }
  }

  Future<ProcessedAttachment> processFile(
    AttachmentInput file, {
    bool retainBinaryData = true,
  }) async {
    final filePath = file.path.trim();
    if (filePath.isEmpty) {
      throw FileExtractionException(
        'Không thể truy cập đường dẫn file "${file.name}".',
      );
    }

    // Read and validate the source before copying it into the managed store.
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

    // The chat screen sends from the managed file path later. Do not retain
    // large image/PDF byte arrays for the full duration of AI generation.
    final resultFile = !retainBinaryData && extracted.hasBytes
        ? extracted.copyWith(clearBytes: true)
        : extracted;

    return ProcessedAttachment(
      attachment: attachment,
      extractedFile: resultFile,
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
