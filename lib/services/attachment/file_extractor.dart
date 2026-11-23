import 'dart:io';

import 'package:path/path.dart' as p;

import 'models/extracted_file.dart';
import 'models/extracted_file_type.dart';

import 'file_type_detector.dart';

import 'extractors/text_extractor.dart';
import 'extractors/docx_extractor.dart';
import 'extractors/xlsx_extractor.dart';
import 'extractors/pptx_extractor.dart';
import 'extractors/pdf_extractor.dart';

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

  /// Trích xuất file và trả về kết quả thống nhất.
  Future<ExtractedFile> extract(String filePath) async {
    if (filePath.trim().isEmpty) {
      throw const FileExtractionException(
        'Đường dẫn file không được để trống.',
      );
    }

    final file = File(filePath);

    if (!await file.exists()) {
      throw FileExtractionException('Không tìm thấy file: $filePath');
    }

    final stat = await file.stat();

    if (stat.type != FileSystemEntityType.file) {
      throw const FileExtractionException(
        'Đường dẫn không trỏ đến một file hợp lệ.',
      );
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

    final extension = _detector.getExtension(filePath);
    final type = _detector.detectType(filePath);

    if (type == ExtractedFileType.unknown) {
      throw UnsupportedFileFormatException(
        'Định dạng .$extension chưa được hỗ trợ.',
      );
    }

    final fileName = p.basename(filePath);
    final mimeType = MimeUtils.getMimeType(extension);

    try {
      switch (type) {
        case ExtractedFileType.image:
          final bytes = await file.readAsBytes();

          return ExtractedFile(
            fileName: fileName,
            extension: extension,
            mimeType: mimeType,
            type: type,
            size: stat.size,
            bytes: bytes,
            path: filePath,
          );

        case ExtractedFileType.text:
          final text = await _textExtractor.extract(filePath);

          return _createTextResult(
            fileName: fileName,
            extension: extension,
            mimeType: mimeType,
            type: type,
            text: text,
            size: stat.size,
            path: filePath,
          );

        case ExtractedFileType.document:
          final bytes = await file.readAsBytes();
          final text = await _docxExtractor.extract(bytes);

          return _createTextResult(
            fileName: fileName,
            extension: extension,
            mimeType: mimeType,
            type: type,
            text: text,
            size: stat.size,
            path: filePath,
          );

        case ExtractedFileType.spreadsheet:
          final bytes = await file.readAsBytes();
          final text = await _xlsxExtractor.extract(bytes);

          return _createTextResult(
            fileName: fileName,
            extension: extension,
            mimeType: mimeType,
            type: type,
            text: text,
            size: stat.size,
            path: filePath,
          );

        case ExtractedFileType.presentation:
          final bytes = await file.readAsBytes();
          final text = await _pptxExtractor.extract(bytes);

          return _createTextResult(
            fileName: fileName,
            extension: extension,
            mimeType: mimeType,
            type: type,
            text: text,
            size: stat.size,
            path: filePath,
          );

        case ExtractedFileType.pdf:
          final bytes = await file.readAsBytes();
          final text = await _pdfExtractor.extract(filePath);

          return ExtractedFile(
            fileName: fileName,
            extension: extension,
            mimeType: 'application/pdf',
            type: type,
            size: stat.size,
            bytes: bytes,
            text: text,
            path: filePath,
          );

        case ExtractedFileType.unknown:
          throw UnsupportedFileFormatException(
            'Định dạng .$extension chưa được hỗ trợ.',
          );
      }
    } on FileExtractionException {
      rethrow;
    } catch (e) {
      throw FileExtractionException('Không thể xử lý file "$fileName": $e');
    }
  }

  ExtractedFile _createTextResult({
    required String fileName,
    required String extension,
    required String mimeType,
    required ExtractedFileType type,
    required String text,
    required int size,
    required String path,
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
