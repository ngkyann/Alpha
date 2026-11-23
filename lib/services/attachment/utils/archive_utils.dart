import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

class ArchiveUtils {
  const ArchiveUtils._();

  /// Giải nén dữ liệu ZIP từ bytes.
  static Archive decode(Uint8List bytes) {
    try {
      return ZipDecoder().decodeBytes(bytes);
    } catch (e) {
      throw ArchiveExtractionException('Không thể giải nén file ZIP: $e');
    }
  }

  /// Lấy nội dung file bên trong archive.
  static Uint8List? readFile(Archive archive, String filePath) {
    final file = archive.findFile(filePath);

    if (file == null) return null;

    return file.content;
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
