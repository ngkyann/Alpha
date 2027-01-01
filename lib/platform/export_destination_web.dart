import 'dart:typed_data';

/// Web relies on browser-managed downloads via `FilePicker.saveFile`.
Future<String?> saveBytesToExportFolder({
  required Uint8List bytes,
  required String fileName,
  String? customDir,
}) async => null;

Future<String?> defaultDownloadsFolderLabel() async => null;
