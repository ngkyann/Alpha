import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Output sink that strictly aborts decompression the instant written bytes
/// exceed [maxBytes], preventing ZIP-bomb OOM spikes before allocation.
class BoundedOutputStream extends OutputStream {
  final int maxBytes;
  final String entryName;
  Uint8List _buffer = Uint8List(0);
  int _length = 0;

  BoundedOutputStream({
    required this.maxBytes,
    required this.entryName,
    super.byteOrder = ByteOrder.littleEndian,
  });

  @override
  int get length => _length;

  void _ensureCapacity(int needed) {
    if (needed > maxBytes) {
      throw ArchiveExtractionException(
        'Dữ liệu giải nén của "$entryName" vượt giới hạn an toàn ($maxBytes bytes).',
      );
    }
    if (needed <= _buffer.length) return;
    final doubled = _buffer.isEmpty ? 4096 : _buffer.length * 2;
    final nextCap = math.min(maxBytes, math.max(doubled, needed));
    final next = Uint8List(nextCap);
    if (_length > 0) next.setRange(0, _length, _buffer);
    _buffer = next;
  }

  @override
  void clear() {
    _length = 0;
  }

  @override
  void flush() {}

  @override
  void reserve(int total) {
    if (total > maxBytes) {
      throw ArchiveExtractionException(
        'Dữ liệu giải nén của "$entryName" vượt giới hạn an toàn ($maxBytes bytes).',
      );
    }
    if (total > _buffer.length) {
      final next = Uint8List(total);
      if (_length > 0) next.setRange(0, _length, _buffer);
      _buffer = next;
    }
  }

  @override
  void writeByte(int value) {
    _ensureCapacity(_length + 1);
    _buffer[_length++] = value & 0xff;
  }

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    final count = length ?? bytes.length;
    if (count <= 0) return;
    _ensureCapacity(_length + count);
    _buffer.setRange(_length, _length + count, bytes);
    _length += count;
  }

  @override
  void writeRange(Uint8List bytes, int start, int end) {
    final count = end - start;
    if (count <= 0) return;
    _ensureCapacity(_length + count);
    _buffer.setRange(_length, _length + count, bytes, start);
    _length += count;
  }

  @override
  void writeStream(InputStream stream) {
    while (!stream.isEOS) {
      final chunk = stream.readBytes(65536).toUint8List();
      if (chunk.isEmpty) break;
      writeBytes(chunk);
    }
  }

  @override
  Uint8List subset(int start, [int? end]) {
    var s = start < 0 ? _length + start : start;
    var e = end == null ? _length : (end < 0 ? _length + end : end);
    s = s.clamp(0, _length);
    e = e.clamp(s, _length);
    return Uint8List.sublistView(_buffer, s, e);
  }

  @override
  void writeBackReference(int distance, int count) {
    if (distance <= 0 || distance > _length) {
      throw ArchiveExtractionException(
        'Luồng giải nén không hợp lệ trong "$entryName".',
      );
    }
    _ensureCapacity(_length + count);
    var dst = _length;
    final srcStart = _length - distance;
    for (var i = 0; i < count; i++) {
      _buffer[dst + i] = _buffer[srcStart + (i % distance)];
    }
    _length += count;
  }

  @override
  Uint8List getBytes() => Uint8List.fromList(Uint8List.sublistView(_buffer, 0, _length));
}

class ArchiveUtils {
  const ArchiveUtils._();

  static const int maxEntryCount = 500;
  static const int maxEntryBytes = 10 * 1024 * 1024; // 10 MB per file
  static const int maxTotalUncompressedBytes = 25 * 1024 * 1024; // 25 MB total
  static const double maxCompressionRatio = 50.0;
  static const double maxStructuredCompressionRatio = 100.0;
  static const int minRatioCheckBytes = 64 * 1024;

  static double ratioLimitForEntry(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.json') ||
        lower.endsWith('.xml') ||
        lower.endsWith('.rels') ||
        lower.endsWith('.txt') ||
        lower.endsWith('.md')) {
      return maxStructuredCompressionRatio;
    }
    return maxCompressionRatio;
  }

  /// Quét trước Central Directory của file ZIP ở mức byte thô để chặn
  /// UNIX symlink (ngăn `ZipDecoder.decodeStream` trong package:archive tự
  /// giải nén symlink trước khi kiểm tra), vượt số mục, trùng tên, vượt dung
  /// lượng hoặc tỷ lệ nén bất thường.
  static void preScanZipCentralDirectory(
    Uint8List bytes, {
    required int maxEntries,
    required int maxSingleEntryBytes,
    required int maxTotalUncompressedBytes,
    void Function(String filename)? onEntryName,
  }) {
    if (bytes.length < 22) {
      throw const ArchiveExtractionException('File ZIP quá nhỏ hoặc không hợp lệ.');
    }
    int u16(int off) => bytes[off] | (bytes[off + 1] << 8);
    int u32(int off) =>
        bytes[off] |
        (bytes[off + 1] << 8) |
        (bytes[off + 2] << 16) |
        (bytes[off + 3] << 24);

    // Search backwards for End of Central Directory (0x06054b50).
    final minEocd = math.max(0, bytes.length - 65557);
    var eocdOffset = -1;
    for (var i = bytes.length - 22; i >= minEocd; i--) {
      if (bytes[i] == 0x50 &&
          bytes[i + 1] == 0x4b &&
          bytes[i + 2] == 0x05 &&
          bytes[i + 3] == 0x06) {
        eocdOffset = i;
        break;
      }
    }
    if (eocdOffset < 0) {
      throw const ArchiveExtractionException('Không tìm thấy End of Central Directory trong file ZIP.');
    }

    final totalEntries = u16(eocdOffset + 10);
    final cdSize = u32(eocdOffset + 12);
    final cdOffset = u32(eocdOffset + 16);
    if (totalEntries > maxEntries) {
      throw ArchiveExtractionException(
        'File ZIP có quá nhiều mục ($totalEntries > $maxEntries).',
      );
    }
    if (cdOffset == 0xffffffff || cdSize == 0xffffffff) {
      throw const ArchiveExtractionException(
        'Định dạng ZIP64 không được hỗ trợ để đảm bảo giới hạn an toàn.',
      );
    }
    if (cdOffset > bytes.length || cdSize > bytes.length - cdOffset) {
      throw const ArchiveExtractionException('Central Directory của file ZIP bị hỏng.');
    }

    final seen = <String>{};
    var pos = cdOffset;
    final cdEnd = cdOffset + cdSize;
    var parsedCount = 0;
    var totalUncompressed = 0;

    while (pos < cdEnd) {
      if (pos + 46 > bytes.length || u32(pos) != 0x02014b50) {
        throw const ArchiveExtractionException('Header Central Directory trong file ZIP không hợp lệ.');
      }
      final versionMadeBy = u16(pos + 4);
      final compressedSize = u32(pos + 20);
      final uncompressedSize = u32(pos + 24);
      final nameLen = u16(pos + 28);
      final extraLen = u16(pos + 30);
      final commentLen = u16(pos + 32);
      final externalAttrs = u32(pos + 38);
      final headerEnd = pos + 46 + nameLen + extraLen + commentLen;
      if (headerEnd > cdEnd) {
        throw const ArchiveExtractionException('Mục Central Directory bị cắt cụt.');
      }

      parsedCount++;
      if (parsedCount > maxEntries) {
        throw ArchiveExtractionException(
          'File ZIP có quá nhiều mục ($parsedCount > $maxEntries).',
        );
      }

      final osCode = (versionMadeBy >> 8) & 0xff;
      final unixMode = (externalAttrs >> 16) & 0xf000;
      if (osCode == 3 && unixMode == 0xa000) {
        throw const ArchiveExtractionException(
          'Từ chối file ZIP chứa liên kết tượng trưng (UNIX symlink) để đảm bảo an toàn.',
        );
      }

      final filename = utf8.decode(
        Uint8List.sublistView(bytes, pos + 46, pos + 46 + nameLen),
        allowMalformed: true,
      );
      onEntryName?.call(filename);
      if (!seen.add(filename)) {
        throw ArchiveExtractionException(
          'Phát hiện mục trùng lặp trong file ZIP: "$filename".',
        );
      }

      if (!filename.endsWith('/')) {
        if (uncompressedSize == 0xffffffff || compressedSize == 0xffffffff) {
          throw ArchiveExtractionException(
            'Mục "$filename" dùng ZIP64 không được hỗ trợ.',
          );
        }
        if (uncompressedSize > maxSingleEntryBytes) {
          throw ArchiveExtractionException(
            'Mục "$filename" vượt giới hạn dung lượng (${maxSingleEntryBytes ~/ (1024 * 1024)} MB).',
          );
        }
        totalUncompressed += uncompressedSize;
        if (totalUncompressed > maxTotalUncompressedBytes) {
          throw ArchiveExtractionException(
            'Tổng dung lượng giải nén vượt giới hạn (${maxTotalUncompressedBytes ~/ (1024 * 1024)} MB).',
          );
        }
        if (compressedSize == 0 && uncompressedSize > 0) {
          throw ArchiveExtractionException(
            'Phát hiện tỷ lệ nén bất thường trong mục "$filename".',
          );
        }
        if (compressedSize > 0 &&
            uncompressedSize > minRatioCheckBytes &&
            uncompressedSize / compressedSize > ratioLimitForEntry(filename)) {
          throw ArchiveExtractionException(
            'Phát hiện tỷ lệ nén vượt ngưỡng an toàn trong mục "$filename".',
          );
        }
      }
      pos = headerEnd;
    }
  }

  /// Giải nén dữ liệu ZIP từ bytes với bảo vệ chống ZIP bomb, symlink và trùng tên mục.
  static Archive decode(Uint8List bytes) {
    preScanZipCentralDirectory(
      bytes,
      maxEntries: maxEntryCount,
      maxSingleEntryBytes: maxEntryBytes,
      maxTotalUncompressedBytes: maxTotalUncompressedBytes,
    );
    try {
      final decoder = ZipDecoder();
      final archive = decoder.decodeStream(InputMemoryStream(bytes));
      final headers = decoder.directory.fileHeaders;

      if (headers.length > maxEntryCount) {
        throw ArchiveExtractionException(
          'File ZIP có quá nhiều mục (${headers.length} > $maxEntryCount).',
        );
      }

      final seenNames = <String>{};
      var totalUncompressed = 0;
      for (final header in headers) {
        final zf = header.file;
        if (zf == null) continue;
        final filename = zf.filename;
        if (!seenNames.add(filename)) {
          throw ArchiveExtractionException(
            'Phát hiện mục trùng lặp trong file ZIP: "$filename".',
          );
        }
        final uncompressed = zf.uncompressedSize;
        final compressed = zf.compressedSize;

        if (uncompressed < 0 || uncompressed > maxEntryBytes) {
          throw ArchiveExtractionException(
            'Mục "$filename" vượt giới hạn dung lượng (${maxEntryBytes ~/ (1024 * 1024)} MB).',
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
            'Phát hiện tỷ lệ nén bất thường trong mục "$filename".',
          );
        }
        if (compressed > 0 &&
            uncompressed > minRatioCheckBytes &&
            uncompressed / compressed > ratioLimitForEntry(filename)) {
          throw ArchiveExtractionException(
            'Phát hiện tỷ lệ nén vượt ngưỡng an toàn trong mục "$filename".',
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

  /// Giải nén an toàn theo luồng có giới hạn dung lượng thực tế, dừng ngay khi vượt ngưỡng.
  static Uint8List? readFile(Archive archive, String filePath) {
    final file = archive.findFile(filePath);
    if (file == null) return null;

    if (file.size > maxEntryBytes) {
      throw ArchiveExtractionException(
        'Mục "$filePath" vượt giới hạn dung lượng (${maxEntryBytes ~/ (1024 * 1024)} MB).',
      );
    }

    final sink = BoundedOutputStream(
      maxBytes: maxEntryBytes,
      entryName: filePath,
    );
    file.writeContent(sink, freeMemory: true);
    return sink.getBytes();
  }

  /// Đọc nội dung file ZIP dưới dạng UTF-8 (fallback an toàn với mã hóa không chuẩn).
  static String? readText(Archive archive, String filePath) {
    final bytes = readFile(archive, filePath);

    if (bytes == null) return null;

    try {
      return utf8.decode(bytes);
    } on FormatException {
      return utf8.decode(bytes, allowMalformed: true);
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
