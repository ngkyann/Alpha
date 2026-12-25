import 'dart:typed_data';
import 'package:xml/xml.dart';

import '../utils/archive_utils.dart';
import '../utils/xml_utils.dart';

class DocxExtractor {
  const DocxExtractor();

  /// Trích xuất nội dung DOCX từ bytes.
  Future<String> extract(Uint8List bytes) async {
    if (bytes.isEmpty) {
      throw const DocxExtractionException('File DOCX không có dữ liệu.');
    }

    try {
      final archive = ArchiveUtils.decode(bytes);

      final documentXml = ArchiveUtils.readText(archive, 'word/document.xml');

      if (documentXml == null) {
        throw const DocxExtractionException(
          'Không tìm thấy word/document.xml.',
        );
      }

      final document = XmlUtils.parse(documentXml);

      final body = XmlUtils.findElement(document, 'body');

      if (body == null) {
        throw const DocxExtractionException(
          'Không tìm thấy nội dung chính của DOCX.',
        );
      }

      final result = <String>[];

      // Duyệt đệ quy các phần tử để giữ thứ tự giữa đoạn văn, bảng, và content controls (w:sdt).
      void collectContainer(XmlElement container) {
        for (final child in container.children.whereType<XmlElement>()) {
          switch (child.name.local) {
            case 'p':
              final paragraph = _extractParagraph(child);
              if (paragraph.isNotEmpty) {
                result.add(paragraph);
              }
            case 'tbl':
              final table = _extractTable(child);
              if (table.isNotEmpty) {
                result.add(table);
              }
            case 'sdt':
              final sdtContent = XmlUtils.childElements(child, 'sdtContent');
              for (final content in sdtContent) {
                collectContainer(content);
              }
            case 'txbxContent':
              collectContainer(child);
          }
        }
      }

      collectContainer(body);

      return result.join('\n\n').trim();
    } on DocxExtractionException {
      rethrow;
    } catch (e) {
      throw DocxExtractionException('Không thể trích xuất DOCX: $e');
    }
  }

  /// Trích xuất một đoạn văn.
  String _extractParagraph(XmlElement paragraph) {
    final buffer = StringBuffer();

    for (final node in paragraph.descendantElements) {
      switch (node.name.local) {
        case 't':
          buffer.write(node.innerText);

        case 'tab':
          buffer.write('\t');

        case 'br':
          buffer.write('\n');

        case 'cr':
          buffer.write('\n');
      }
    }

    return buffer.toString().trim();
  }

  /// Trích xuất bảng.
  String _extractTable(XmlElement table) {
    final rows = <String>[];

    for (final row in table.children.whereType<XmlElement>()) {
      if (row.name.local != 'tr') continue;

      final cells = <String>[];

      for (final cell in row.children.whereType<XmlElement>()) {
        if (cell.name.local != 'tc') continue;

        final paragraphs = cell.children
            .whereType<XmlElement>()
            .where((element) => element.name.local == 'p')
            .map(_extractParagraph)
            .where((text) => text.isNotEmpty);

        cells.add(paragraphs.join(' '));
      }

      if (cells.isNotEmpty) {
        rows.add(cells.join(' | '));
      }
    }

    return rows.join('\n');
  }
}

class DocxExtractionException implements Exception {
  final String message;

  const DocxExtractionException(this.message);

  @override
  String toString() => message;
}
