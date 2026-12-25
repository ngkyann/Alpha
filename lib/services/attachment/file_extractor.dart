import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../../platform/file_bridge.dart';
import 'extractors/docx_extractor.dart';
import 'extractors/pdf_extractor.dart';
import 'extractors/pptx_extractor.dart';
import 'extractors/text_extractor.dart';
import 'extractors/xlsx_extractor.dart';
import 'file_type_detector.dart';
import 'models/attachment_input.dart';
import 'models/extracted_file.dart';
import 'models/extracted_file_type.dart';
import 'utils/mime_utils.dart';

class FileExtractor {
  FileExtractor({
    FileTypeDetector? detector,
    TextExtractor? textExtractor,
    DocxExtractor? docxExtractor,
    XlsxExtractor? xlsxExtractor,
    PptxExtractor? pptxExtractor,
    PdfExtractor? pdfExtractor,
    this.maxFileSizeBytes = 50 * 1024 * 1024,
  }) : _detector = detector ?? const FileTypeDetector(),
       _textExtractor = textExtractor ?? const TextExtractor(),
       _docxExtractor = docxExtractor ?? const DocxExtractor(),
       _xlsxExtractor = xlsxExtractor ?? const XlsxExtractor(),
       _pptxExtractor = pptxExtractor ?? const PptxExtractor(),
       _pdfExtractor = pdfExtractor ?? const PdfExtractor();

  final FileTypeDetector _detector;
  final TextExtractor _textExtractor;
  final DocxExtractor _docxExtractor;
  final XlsxExtractor _xlsxExtractor;
  final PptxExtractor _pptxExtractor;
  final PdfExtractor _pdfExtractor;

  final int maxFileSizeBytes;

  /// Trích xuất từ đường dẫn file (native) hoặc virtual path (Web), kèm optional inlineBase64.
  Future<ExtractedFile> extract(
    String filePath, {
    String? inlineBase64,
    String? fallbackFileName,
  }) async {
    if (filePath.trim().isEmpty &&
        (inlineBase64 == null || inlineBase64.isEmpty)) {
      throw const FileExtractionException(
        'Đường dẫn file không được để trống.',
      );
    }

    final stat = await FileBridge.stat(filePath, inlineBase64: inlineBase64);
    if (stat == null) {
      throw FileExtractionException('Không tìm thấy file: $filePath');
    }
    if (stat.size <= 0) {
      throw const FileExtractionException('File không có dữ liệu.');
    }
    if (stat.size > maxFileSizeBytes) {
      throw FileExtractionException(
        'File vượt quá giới hạn '
        '${(maxFileSizeBytes / (1024 * 1024)).round()} MB.',
      );
    }

    final fileName = fallbackFileName?.isNotEmpty == true
        ? fallbackFileName!
        : p.basename(filePath);
    final bytes = await FileBridge.readBytes(
      filePath,
      inlineBase64: inlineBase64,
    );
    if (bytes == null) {
      throw FileExtractionException('Không tìm thấy file: $filePath');
    }

    return extractBytes(bytes, fileName: fileName, path: filePath);
  }

  /// Trích xuất trực tiếp từ [AttachmentInput] (hỗ trợ cả Web bytes và native path).
  Future<ExtractedFile> extractInput(AttachmentInput input) async {
    if (input.hasBytes) {
      return extractBytes(
        input.bytes!,
        fileName: input.name,
        path: input.path.isNotEmpty ? input.path : null,
      );
    }
    return extract(
      input.path,
      inlineBase64: input.existingInlineData,
      fallbackFileName: input.name,
    );
  }

  /// Trích xuất trực tiếp từ bytes (dùng chung cho mọi nền tảng, bao gồm Web).
  Future<ExtractedFile> extractBytes(
    Uint8List bytes, {
    required String fileName,
    String? path,
  }) async {
    if (bytes.isEmpty) {
      throw const FileExtractionException('File không có dữ liệu.');
    }

    if (bytes.length > maxFileSizeBytes) {
      throw FileExtractionException(
        'File vượt quá giới hạn '
        '${(maxFileSizeBytes / (1024 * 1024)).round()} MB.',
      );
    }

    final extension = _detector.getExtension(fileName);
    final type = _detector.detectType(fileName);

    if (type == ExtractedFileType.unknown) {
      throw UnsupportedFileFormatException(
        'Định dạng .$extension chưa được hỗ trợ.',
      );
    }

    final cleanName = p.basename(fileName);
    final mimeType = MimeUtils.getMimeType(extension);

    try {
      switch (type) {
        case ExtractedFileType.image:
          return ExtractedFile(
            fileName: cleanName,
            extension: extension,
            mimeType: mimeType,
            type: type,
            size: bytes.length,
            bytes: bytes,
            path: path,
          );

        case ExtractedFileType.text:
          final text = await _textExtractor.extractBytes(bytes, cleanName);
          return _createTextResult(
            fileName: cleanName,
            extension: extension,
            mimeType: mimeType,
            type: type,
            text: text,
            size: bytes.length,
            path: path,
          );

        case ExtractedFileType.document:
          final text = await _docxExtractor.extract(bytes);
          return _createTextResult(
            fileName: cleanName,
            extension: extension,
            mimeType: mimeType,
            type: type,
            text: text,
            size: bytes.length,
            path: path,
          );

        case ExtractedFileType.spreadsheet:
          final text = await _xlsxExtractor.extract(bytes);
          return _createTextResult(
            fileName: cleanName,
            extension: extension,
            mimeType: mimeType,
            type: type,
            text: text,
            size: bytes.length,
            path: path,
          );

        case ExtractedFileType.presentation:
          final text = await _pptxExtractor.extract(bytes);
          return _createTextResult(
            fileName: cleanName,
            extension: extension,
            mimeType: mimeType,
            type: type,
            text: text,
            size: bytes.length,
            path: path,
          );

        case ExtractedFileType.pdf:
          final text = await _pdfExtractor.extractBytes(bytes);
          return ExtractedFile(
            fileName: cleanName,
            extension: extension,
            mimeType: 'application/pdf',
            type: type,
            size: bytes.length,
            bytes: bytes,
            text: text,
            path: path,
          );

        case ExtractedFileType.unknown:
          throw UnsupportedFileFormatException(
            'Định dạng .$extension chưa được hỗ trợ.',
          );
      }
    } on FileExtractionException {
      rethrow;
    } catch (e) {
      throw FileExtractionException('Không thể xử lý file "$cleanName": $e');
    }
  }

  ExtractedFile _createTextResult({
    required String fileName,
    required String extension,
    required String mimeType,
    required ExtractedFileType type,
    required String text,
    required int size,
    String? path,
    String? warning,
  }) {
    return ExtractedFile(
      fileName: fileName,
      extension: extension,
      mimeType: mimeType,
      type: type,
      text: text,
      size: size,
      path: path,
      warning: warning,
    );
  }

  bool isSupported(String filePath) {
    return _detector.isSupported(filePath);
  }
}

class FileExtractionException implements Exception {
  final String message;

  const FileExtractionException(this.message);

  @override
  String toString() => message;
}

class UnsupportedFileFormatException extends FileExtractionException {
  const UnsupportedFileFormatException(super.message);
}
