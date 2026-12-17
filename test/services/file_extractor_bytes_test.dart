import 'dart:convert';
import 'dart:typed_data';

import 'package:alpha/models/attachment.dart';
import 'package:alpha/platform/web_attachment_store.dart';
import 'package:alpha/services/attachment/file_extractor.dart';
import 'package:alpha/services/attachment/models/attachment_input.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _zipEntries(Map<String, String> files) {
  final archive = Archive();
  for (final entry in files.entries) {
    final bytes = utf8.encode(entry.value);
    archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  final extractor = FileExtractor();

  tearDown(WebAttachmentStore.clear);

  test('FileExtractor extracts text formats directly from bytes', () async {
    final bytes = Uint8List.fromList(utf8.encode('\uFEFFHello Alpha\nLine 2'));
    final extracted = await extractor.extractInput(
      AttachmentInput(name: 'notes.md', path: '', size: bytes.length, bytes: bytes),
    );

    expect(extracted.isText, isTrue);
    expect(extracted.text, 'Hello Alpha\nLine 2');
    expect(extracted.mimeType, 'text/markdown');
  });

  test('FileExtractor extracts DOCX, XLSX, and PPTX from bytes', () async {
    final docxBytes = _zipEntries({
      'word/document.xml':
          '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
          '<w:body><w:p><w:r><w:t>Hello Docx</w:t></w:r></w:p></w:body></w:document>',
    });
    final docx = await extractor.extractBytes(docxBytes, fileName: 'sample.docx');
    expect(docx.text, 'Hello Docx');

    final xlsxBytes = _zipEntries({
      'xl/workbook.xml':
          '<workbook><sheets><sheet name="Data" sheetId="1" r:id="rId1" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"/></sheets></workbook>',
      'xl/_rels/workbook.xml.rels':
          '<Relationships><Relationship Id="rId1" Target="worksheets/sheet1.xml"/></Relationships>',
      'xl/worksheets/sheet1.xml':
          '<worksheet><sheetData><row><c r="A1" t="inlineStr"><is><t>Cell42</t></is></c></row></sheetData></worksheet>',
    });
    final xlsx = await extractor.extractBytes(xlsxBytes, fileName: 'sheet.xlsx');
    expect(xlsx.text, contains('Cell42'));

    final pptxBytes = _zipEntries({
      'ppt/presentation.xml':
          '<p:presentation xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
          '<p:sldIdLst><p:sldId id="256" r:id="rId1"/></p:sldIdLst></p:presentation>',
      'ppt/_rels/presentation.xml.rels':
          '<Relationships><Relationship Id="rId1" Target="slides/slide1.xml"/></Relationships>',
      'ppt/slides/slide1.xml':
          '<p:sld xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">'
          '<p:cSld><p:spTree><p:sp><p:txBody><a:p><a:r><a:t>Slide One</a:t></a:r></a:p></p:txBody></p:sp></p:spTree></p:cSld></p:sld>',
    });
    final pptx = await extractor.extractBytes(pptxBytes, fileName: 'deck.pptx');
    expect(pptx.text, contains('Slide One'));
  });

  test('WebAttachmentStore and Attachment inlineData round-trip safely', () {
    final payload = Uint8List.fromList([1, 2, 3, 4, 5]);
    WebAttachmentStore.put('web://attachments/1_img.png', payload);

    final encoded = WebAttachmentStore.encodeForPersistence(payload);
    expect(encoded, isNotNull);

    final attachment = Attachment(
      id: '1',
      name: 'img.png',
      path: 'web://attachments/1_img.png',
      type: AttachmentType.image,
      size: payload.length,
      inlineData: encoded,
    );

    final restored = Attachment.fromMap(attachment.toMap());
    WebAttachmentStore.clear();

    final recoveredBytes = WebAttachmentStore.get(
      restored.path,
      inlineBase64: restored.inlineData,
    );
    expect(recoveredBytes, payload);
  });
}
