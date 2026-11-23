import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../utils/archive_utils.dart';
import '../utils/xml_utils.dart';

class PptxExtractor {
  const PptxExtractor();

  Future<String> extract(Uint8List bytes) async {
    if (bytes.isEmpty) {
      throw const PptxExtractionException('File PPTX không có dữ liệu.');
    }

    try {
      final archive = ArchiveUtils.decode(bytes);

      final presentationXml = ArchiveUtils.readText(
        archive,
        'ppt/presentation.xml',
      );

      if (presentationXml == null) {
        throw const PptxExtractionException(
          'Không tìm thấy ppt/presentation.xml.',
        );
      }

      final presentation = XmlUtils.parse(presentationXml);
      final relationships = _readRelationships(archive);

      final slideIds = XmlUtils.findElements(presentation, 'sldId');

      final result = <String>[];

      var slideNumber = 0;

      for (final slideId in slideIds) {
        final relationshipId = _getRelationshipId(slideId);

        if (relationshipId == null) continue;

        final target = relationships[relationshipId];

        if (target == null) continue;

        final slidePath = _resolveSlidePath(target);

        final slideXml = ArchiveUtils.readText(archive, slidePath);

        if (slideXml == null) continue;

        final slide = XmlUtils.parse(slideXml);

        slideNumber++;

        final content = _extractSlideContent(slide);

        if (content.isNotEmpty) {
          result.add('## Slide $slideNumber\n$content');
        }
      }

      if (result.isEmpty) {
        return '';
      }

      return result.join('\n\n').trim();
    } on PptxExtractionException {
      rethrow;
    } catch (e) {
      throw PptxExtractionException('Không thể trích xuất PPTX: $e');
    }
  }

  /// Đọc quan hệ giữa presentation và các slide.
  Map<String, String> _readRelationships(Archive archive) {
    final xml = ArchiveUtils.readText(
      archive,
      'ppt/_rels/presentation.xml.rels',
    );

    if (xml == null) return {};

    final document = XmlUtils.parse(xml);
    final result = <String, String>{};

    for (final relationship in XmlUtils.findElements(
      document,
      'Relationship',
    )) {
      final id = XmlUtils.getAttribute(relationship, 'Id');
      final target = XmlUtils.getAttribute(relationship, 'Target');

      if (id != null && target != null) {
        result[id] = target;
      }
    }

    return result;
  }

  /// Lấy relationship ID của slide.
  String? _getRelationshipId(XmlElement element) {
    for (final attribute in element.attributes) {
      if (attribute.name.local == 'id') {
        return attribute.value;
      }
    }

    return null;
  }

  /// Chuẩn hóa đường dẫn slide.
  String _resolveSlidePath(String target) {
    final normalized = target.replaceAll('\\', '/');

    if (normalized.startsWith('/')) {
      return normalized.substring(1);
    }

    if (normalized.startsWith('ppt/')) {
      return normalized;
    }

    return 'ppt/$normalized';
  }

  /// Trích xuất nội dung của một slide.
  String _extractSlideContent(XmlDocument slide) {
    final result = <String>[];

    final textBodyElements = XmlUtils.findElements(slide, 'sp');

    for (final shape in textBodyElements) {
      final paragraphs = <String>[];

      for (final paragraph in XmlUtils.findElements(shape, 'p')) {
        final buffer = StringBuffer();

        for (final node in paragraph.descendantElements) {
          switch (node.name.local) {
            case 't':
              buffer.write(node.innerText);

            case 'br':
              buffer.write('\n');
          }
        }

        final text = buffer.toString().trim();

        if (text.isNotEmpty) {
          paragraphs.add(text);
        }
      }

      if (paragraphs.isNotEmpty) {
        result.add(paragraphs.join('\n'));
      }
    }

    // Trích xuất bảng trong slide.
    for (final table in XmlUtils.findElements(slide, 'tbl')) {
      final rows = _extractTable(table);

      if (rows.isNotEmpty) {
        result.add(rows);
      }
    }

    return result.join('\n').trim();
  }

  /// Trích xuất bảng trong slide.
  String _extractTable(XmlElement table) {
    final rows = <String>[];

    for (final row in XmlUtils.findElements(table, 'tr')) {
      final cells = <String>[];

      for (final cell in XmlUtils.findElements(row, 'tc')) {
        final text = XmlUtils.extractText(cell, elementName: 't').trim();

        cells.add(text);
      }

      if (cells.isNotEmpty) {
        rows.add(cells.join(' | '));
      }
    }

    return rows.join('\n');
  }
}

class PptxExtractionException implements Exception {
  final String message;

  const PptxExtractionException(this.message);

  @override
  String toString() => message;
}
