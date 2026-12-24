import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

class ArchiveUtils {
  const ArchiveUtils._();

  static const int maxEntryCount = 500;
  static const int maxEntryBytes = 10 * 1024 * 1024; // 10 MB per file
  static const int maxTotalUncompressedBytes = 25 * 1024 * 1024; // 25 MB total
  static const double maxCompressionRatio = 50.0;

  /// Giải nén dữ liệu ZIP từ bytes với bảo vệ chống ZIP bomb.
  static Archive decode(Uint8List bytes) {
    try {
      final decoder = ZipDecoder();
      final archive = decoder.decodeStream(InputMemoryStream(bytes));
      final headers = decoder.directory.fileHeaders;

      if (headers.length > maxEntryCount) {
        throw ArchiveExtractionException(
          'File ZIP có quá nhiều mục (${headers.length} > $maxEntryCount).',
        );
      }

      var totalUncompressed = 0;
      for (final header in headers) {
        final zf = header.file;
        if (zf == null) continue;
        final uncompressed = zf.uncompressedSize;
        final compressed = zf.compressedSize;

        if (uncompressed < 0 || uncompressed > maxEntryBytes) {
          throw ArchiveExtractionException(
            'Mục "${zf.filename}" vượt giới hạn dung lượng (${maxEntryBytes ~/ (1024 * 1024)} MB).',
          );
        }
        totalUncompressed += uncompressed;
        if (totalUncompressed > maxTotalUncompressedBytes) {
          throw ArchiveExtractionException(
            'Tổng dung lượng giải nén vượt giới hạn (${maxTotalUncompressedBytes ~/ (1024 * 1024)} MB).',
          );
        }
        if (compressed == 0 && uncompressed > 0) {
          throw ArchiveExtractionException(
            'Phát hiện tỷ lệ nén bất thường trong mục "${zf.filename}".',
          );
        }
        if (compressed > 0 && uncompressed / compressed > maxCompressionRatio) {
          throw ArchiveExtractionException(
            'Phát hiện tỷ lệ nén vượt ngưỡng an toàn trong mục "${zf.filename}".',
          );
        }
      }

      return archive;
    } on ArchiveExtractionException {
      rethrow;
    } catch (e) {
      throw ArchiveExtractionException('Không thể giải nén file ZIP: $e');
    }
  }

  /// Lấy nội dung file bên trong archive, kiểm tra lại dung lượng thực tế sau giải nén.
  static Uint8List? readFile(Archive archive, String filePath) {
    final file = archive.findFile(filePath);

    if (file == null) return null;

    if (file.size > maxEntryBytes) {
      throw ArchiveExtractionException(
        'Mục "$filePath" vượt giới hạn dung lượng (${maxEntryBytes ~/ (1024 * 1024)} MB).',
      );
    }

    final data = file.content;
    if (data.length > maxEntryBytes) {
      throw ArchiveExtractionException(
        'Dữ liệu thực tế của "$filePath" vượt giới hạn an toàn.',
      );
    }
    return data;
  }

  /// Đọc nội dung file ZIP dưới dạng UTF-8.
  static String? readText(Archive archive, String filePath) {
    final bytes = readFile(archive, filePath);

    if (bytes == null) return null;

    try {
      return utf8.decode(bytes);
    } catch (e) {
      throw ArchiveExtractionException('Không thể đọc nội dung $filePath: $e');
    }
  }

  /// Kiểm tra file có tồn tại trong archive không.
  static bool contains(Archive archive, String filePath) {
    return archive.findFile(filePath) != null;
  }

  /// Lấy danh sách đường dẫn file bên trong archive.
  static List<String> getFilePaths(Archive archive) {
    return archive.files
        .where((file) => file.isFile)
        .map((file) => file.name)
        .toList(growable: false);
  }

  /// Lấy các file theo tiền tố đường dẫn.
  static List<ArchiveFile> getFilesByPrefix(Archive archive, String prefix) {
    return archive.files
        .where((file) => file.isFile && file.name.startsWith(prefix))
        .toList(growable: false);
  }
}

class ArchiveExtractionException implements Exception {
  final String message;

  const ArchiveExtractionException(this.message);

  @override
  String toString() => message;
}
