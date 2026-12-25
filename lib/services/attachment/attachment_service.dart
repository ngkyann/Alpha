import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:uuid/uuid.dart';

import '../../models/attachment.dart';
import '../../platform/file_bridge.dart';
import '../../platform/web_attachment_store.dart';
import 'attachment_storage_service.dart';
import 'file_extractor.dart';
import 'models/attachment_input.dart';
import 'models/extracted_file.dart';

class ProcessedAttachment {
  final Attachment attachment;
  final ExtractedFile extractedFile;
  final bool isExistingReference;

  const ProcessedAttachment({
    required this.attachment,
    required this.extractedFile,
    this.isExistingReference = false,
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
  /// into memory at the same time. Works uniformly for both file paths and
  /// in-memory byte payloads (Web).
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
  /// Never deletes files reused by reference from global Storage.
  Future<void> deleteProcessedFiles(
    List<ProcessedAttachment> processedFiles,
  ) async {
    for (final item in processedFiles) {
      if (item.isExistingReference) continue;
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
    if (!file.hasBytes && filePath.isEmpty) {
      throw FileExtractionException(
        'Không thể truy cập dữ liệu file "${file.name}".',
      );
    }

    final extracted = await _fileExtractor.extractInput(file);
    final attachmentId = _uuid.v4();

    // Reuse managed files picked from Storage without duplicating disk bytes.
    if (file.isExistingReference && filePath.isNotEmpty) {
      final attachment = Attachment(
        id: attachmentId,
        name: extracted.fileName,
        path: filePath,
        type: _getAttachmentType(extracted),
        mimeType: file.existingMimeType ?? extracted.mimeType,
        size: file.size ?? extracted.size,
        inlineData: file.existingInlineData,
      );
      final resultFile = !retainBinaryData && extracted.hasBytes
          ? extracted.copyWith(clearBytes: true)
          : extracted;
      return ProcessedAttachment(
        attachment: attachment,
        extractedFile: resultFile,
        isExistingReference: true,
      );
    }

    final Uint8List? sourceBytes =
        file.bytes ??
        extracted.bytes ??
        (filePath.isNotEmpty ? await FileBridge.readBytes(filePath) : null);

    final String storedPath;
    if (sourceBytes != null && sourceBytes.isNotEmpty) {
      storedPath = await _storageService.saveBytes(
        bytes: sourceBytes,
        attachmentId: attachmentId,
        fileName: extracted.fileName,
      );
    } else {
      storedPath = await _storageService.saveFile(
        sourcePath: filePath,
        attachmentId: attachmentId,
        fileName: extracted.fileName,
      );
    }

    final String? inlineData =
        kIsWeb && sourceBytes != null
            ? WebAttachmentStore.encodeForPersistence(sourceBytes)
            : null;

    final attachment = Attachment(
      id: attachmentId,
      name: extracted.fileName,
      path: storedPath,
      type: _getAttachmentType(extracted),
      mimeType: extracted.mimeType,
      size: extracted.size,
      inlineData: inlineData,
    );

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
