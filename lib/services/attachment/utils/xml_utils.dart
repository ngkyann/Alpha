import 'package:xml/xml.dart';

class XmlUtils {
  const XmlUtils._();

  /// Parse chuỗi XML thành XmlDocument.
  static XmlDocument parse(String xml) {
    try {
      return XmlDocument.parse(xml);
    } catch (e) {
      throw XmlExtractionException('Không thể phân tích XML: $e');
    }
  }

  /// Lấy tên local của element, bỏ qua namespace prefix.
  ///
  /// Ví dụ:
  /// w:t  -> t
  /// a:p  -> p
  /// x:c  -> c
  static String localName(XmlElement element) {
    return element.name.local;
  }

  /// Tìm tất cả element có tên local tương ứng.
  ///
  /// Không phụ thuộc namespace prefix.
  static Iterable<XmlElement> findElements(XmlNode node, String name) {
    return node.descendantElements.where(
      (element) => localName(element) == name,
    );
  }

  /// Tìm element đầu tiên có tên local tương ứng.
  static XmlElement? findElement(XmlNode node, String name) {
    for (final element in node.descendantElements) {
      if (localName(element) == name) {
        return element;
      }
    }

    return null;
  }

  /// Lấy text từ tất cả element có tên tương ứng.
  static String extractText(
    XmlNode node, {
    String elementName = 't',
    String separator = '',
  }) {
    return findElements(
      node,
      elementName,
    ).map((element) => element.innerText).join(separator);
  }

  /// Lấy nội dung text trực tiếp của một element.
  static String innerText(XmlElement element) {
    return element.innerText;
  }

  /// Lấy giá trị attribute theo tên local.
  static String? getAttribute(XmlElement element, String attributeName) {
    for (final attribute in element.attributes) {
      if (attribute.name.local == attributeName) {
        return attribute.value;
      }
    }

    return null;
  }

  /// Lấy OpenXML relationship ID (ưu tiên `r:id` trước `id` số thứ tự).
  static String? getRelationshipId(XmlElement element) {
    for (final attribute in element.attributes) {
      if (attribute.name.local == 'id' &&
          (attribute.name.prefix == 'r' ||
              attribute.name.qualified == 'r:id')) {
        return attribute.value;
      }
    }

    return getAttribute(element, 'id');
  }

  /// Kiểm tra element có tồn tại không.
  static bool hasElement(XmlNode node, String name) {
    return findElement(node, name) != null;
  }

  /// Lấy danh sách element con trực tiếp theo tên local.
  static List<XmlElement> childElements(XmlElement parent, String name) {
    return parent.children
        .whereType<XmlElement>()
        .where((element) => localName(element) == name)
        .toList(growable: false);
  }

  /// Chuẩn hóa khoảng trắng trong nội dung text.
  static String normalizeText(String text) {
    return text
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }
}

class XmlExtractionException implements Exception {
  final String message;

  const XmlExtractionException(this.message);

  @override
  String toString() => message;
}
