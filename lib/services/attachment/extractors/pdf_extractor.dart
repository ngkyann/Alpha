import 'package:flutter/foundation.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../platform/file_bridge.dart';

class PdfExtractor {
  const PdfExtractor({
    this.maxFileSizeBytes = 50 * 1024 * 1024,
    this.maxPages = 500,
  });

  /// Giới hạn mặc định 50 MB.
  final int maxFileSizeBytes;

  /// Giới hạn số trang xử lý.
  final int maxPages;

  /// Trích xuất văn bản từ đường dẫn PDF (native) hoặc virtual path (Web).
  Future<String> extract(String filePath) async {
    if (filePath.trim().isEmpty) {
      throw const PdfExtractionException('Đường dẫn PDF không được để trống.');
    }

    final stat = await FileBridge.stat(filePath);
    if (stat == null) {
      throw PdfExtractionException('Không tìm thấy file PDF: $filePath');
    }

    if (stat.size <= 0) {
      throw const PdfExtractionException('File PDF không có dữ liệu.');
    }

    if (stat.size > maxFileSizeBytes) {
      throw PdfExtractionException(
        'PDF vượt quá giới hạn '
        '${(maxFileSizeBytes / (1024 * 1024)).round()} MB.',
      );
    }

    if (kIsWeb) {
      final bytes = await FileBridge.readBytes(filePath);
      if (bytes == null) {
        throw PdfExtractionException('Không tìm thấy file PDF: $filePath');
      }
      return extractBytes(bytes);
    }

    return _extractFromDocument(() => PdfDocument.openFile(filePath));
  }

  /// Trích xuất văn bản trực tiếp từ dữ liệu bytes PDF (hỗ trợ đa nền tảng & Web).
  Future<String> extractBytes(Uint8List bytes) async {
    if (bytes.isEmpty) {
      throw const PdfExtractionException('File PDF không có dữ liệu.');
    }

    if (bytes.length > maxFileSizeBytes) {
      throw PdfExtractionException(
        'PDF vượt quá giới hạn '
        '${(maxFileSizeBytes / (1024 * 1024)).round()} MB.',
      );
    }

    return _extractFromDocument(() => PdfDocument.openData(bytes));
  }

  Future<String> _extractFromDocument(
    Future<PdfDocument> Function() openDocument,
  ) async {
    PdfDocument? document;

    try {
      document = await openDocument();

      if (document.isEncrypted) {
        throw const PdfExtractionException(
          'PDF được mã hóa hoặc yêu cầu mật khẩu.',
        );
      }

      final pages = document.pages;

      if (pages.isEmpty) {
        throw const PdfExtractionException('PDF không có trang nào.');
      }

      if (pages.length > maxPages) {
        throw PdfExtractionException(
          'PDF có ${pages.length} trang, vượt quá giới hạn $maxPages trang.',
        );
      }

      final result = <String>[];
      const maxTotalChars = 2000000;
      var totalChars = 0;

      for (final page in pages) {
        final pageText = await page.loadText();
        final text = pageText.fullText.trim();
        if (text.isNotEmpty) {
          final block = '--- Trang ${page.pageNumber} ---\n$text';
          totalChars += block.length;
          if (totalChars > maxTotalChars) {
            final remaining = maxTotalChars - (totalChars - block.length);
            if (remaining > 0) {
              result.add(block.substring(0, remaining));
            }
            break;
          }
          result.add(block);
        }
      }

      return result.join('\n\n').trim();
    } on PdfExtractionException {
      rethrow;
    } catch (e) {
      throw PdfExtractionException('Không thể trích xuất PDF: $e');
    } finally {
      await document?.dispose();
    }
  }
}

class PdfExtractionException implements Exception {
  final String message;

  const PdfExtractionException(this.message);

  @override
  String toString() => message;
}
