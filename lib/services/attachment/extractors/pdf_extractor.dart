import 'dart:io';

import 'package:pdfrx/pdfrx.dart';

class PdfExtractor {
  const PdfExtractor({
    this.maxFileSizeBytes = 50 * 1024 * 1024,
    this.maxPages = 500,
  });

  /// Giới hạn mặc định 50 MB.
  final int maxFileSizeBytes;

  /// Giới hạn số trang xử lý.
  final int maxPages;

  /// Trích xuất văn bản từ PDF.
  Future<String> extract(String filePath) async {
    if (filePath.trim().isEmpty) {
      throw const PdfExtractionException('Đường dẫn PDF không được để trống.');
    }

    final file = File(filePath);

    if (!await file.exists()) {
      throw PdfExtractionException('Không tìm thấy file PDF: $filePath');
    }

    final stat = await file.stat();

    if (stat.size <= 0) {
      throw const PdfExtractionException('File PDF không có dữ liệu.');
    }

    if (stat.size > maxFileSizeBytes) {
      throw PdfExtractionException(
        'PDF vượt quá giới hạn '
        '${(maxFileSizeBytes / (1024 * 1024)).round()} MB.',
      );
    }

    PdfDocument? document;

    try {
      document = await PdfDocument.openFile(filePath);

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

      for (final page in pages) {
        final pageText = await page.loadText();

        final text = pageText.fullText.trim();

        if (text.isNotEmpty) {
          result.add('--- Trang ${page.pageNumber} ---\n$text');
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
