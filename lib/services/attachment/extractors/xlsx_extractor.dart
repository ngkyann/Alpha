import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

import '../utils/archive_utils.dart';
import '../utils/xml_utils.dart';

class XlsxExtractor {
  const XlsxExtractor();

  Future<String> extract(Uint8List bytes) async {
    if (bytes.isEmpty) {
      throw const XlsxExtractionException('File XLSX không có dữ liệu.');
    }

    try {
      final archive = ArchiveUtils.decode(bytes);

      final workbookXml = ArchiveUtils.readText(archive, 'xl/workbook.xml');

      if (workbookXml == null) {
        throw const XlsxExtractionException('Không tìm thấy xl/workbook.xml.');
      }

      final workbook = XmlUtils.parse(workbookXml);
      final sharedStrings = _readSharedStrings(archive);

      final relationships = _readRelationships(archive);

      final sheets = XmlUtils.findElements(workbook, 'sheet');

      final result = <String>[];

      for (final sheet in sheets) {
        final sheetName = XmlUtils.getAttribute(sheet, 'name') ?? 'Worksheet';

        final relationshipId = XmlUtils.getRelationshipId(sheet);

        if (relationshipId == null) continue;

        final target = relationships[relationshipId];

        if (target == null) continue;

        final sheetPath = _resolveSheetPath(target);
        if (sheetPath.isEmpty) continue;

        final sheetXml = ArchiveUtils.readText(archive, sheetPath);

        if (sheetXml == null) continue;

        final sheetDocument = XmlUtils.parse(sheetXml);

        final rows = _readRows(sheetDocument, sharedStrings);

        if (rows.isEmpty) continue;

        result.add('## $sheetName\n${rows.join('\n')}');
      }

      return result.join('\n\n').trim();
    } on XlsxExtractionException {
      rethrow;
    } catch (e) {
      throw XlsxExtractionException('Không thể trích xuất XLSX: $e');
    }
  }

  /// Đọc sharedStrings.xml.
  List<String> _readSharedStrings(Archive archive) {
    final xml = ArchiveUtils.readText(archive, 'xl/sharedStrings.xml');

    if (xml == null) return [];

    final document = XmlUtils.parse(xml);

    return XmlUtils.findElements(document, 'si').map((item) {
      // Một shared string có thể gồm nhiều rich-text runs.
      return XmlUtils.extractText(item, elementName: 't');
    }).toList();
  }

  /// Đọc workbook relationships.
  Map<String, String> _readRelationships(Archive archive) {
    final xml = ArchiveUtils.readText(archive, 'xl/_rels/workbook.xml.rels');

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

  /// Chuẩn hóa đường dẫn worksheet, ngăn traversal `..`.
  String _resolveSheetPath(String target) {
    final normalized = target.replaceAll('\\', '/');
    final joined = normalized.startsWith('/')
        ? normalized.substring(1)
        : (normalized.startsWith('xl/') ? normalized : 'xl/$normalized');
    final resolved = p.posix.normalize(joined);
    if (resolved.startsWith('/') ||
        resolved.startsWith('..') ||
        !resolved.startsWith('xl/')) {
      return '';
    }
    return resolved;
  }

  /// Đọc các hàng trong worksheet.
  List<String> _readRows(XmlDocument document, List<String> sharedStrings) {
    final result = <String>[];

    for (final row in XmlUtils.findElements(document, 'row')) {
      final cells = <String>[];

      for (final cell in XmlUtils.childElements(row, 'c')) {
        final reference = XmlUtils.getAttribute(cell, 'r');
        final type = XmlUtils.getAttribute(cell, 't');

        final valueElement = XmlUtils.findElement(cell, 'v');
        final rawValue = valueElement?.innerText ?? '';

        String value;

        if (type == 's') {
          final index = int.tryParse(rawValue);

          value = index != null && index >= 0 && index < sharedStrings.length
              ? sharedStrings[index]
              : rawValue;
        } else if (type == 'inlineStr') {
          value = XmlUtils.extractText(cell, elementName: 't');
        } else if (type == 'b') {
          value = rawValue == '1' ? 'TRUE' : 'FALSE';
        } else if (type == 'str') {
          value = rawValue;
        } else {
          value = rawValue;
        }

        final formula = XmlUtils.findElement(cell, 'f');

        if (formula != null && value.isEmpty) {
          value = '=${formula.innerText}';
        }

        if (value.isNotEmpty) {
          final label = reference == null ? '' : '$reference: ';
          cells.add('$label$value');
        }
      }

      if (cells.isNotEmpty) {
        result.add(cells.join(' | '));
      }
    }

    return result;
  }
}

class XlsxExtractionException implements Exception {
  final String message;

  const XlsxExtractionException(this.message);

  @override
  String toString() => message;
}
