import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Writes [bytes] directly into [customDir] or the OS Downloads folder
/// (falling back to Documents if Downloads is unavailable on this device).
/// Returns the written absolute file path, or `null` on failure.
Future<String?> saveBytesToExportFolder({
  required Uint8List bytes,
  required String fileName,
  String? customDir,
}) async {
  try {
    Directory? target;
    if (customDir != null && customDir.trim().isNotEmpty) {
      final dir = Directory(customDir.trim());
      if (await dir.exists()) {
        target = dir;
      }
    }
    target ??= await getDownloadsDirectory();
    target ??= await getApplicationDocumentsDirectory();

    final safeName = p.basename(fileName.trim());
    if (safeName.isEmpty) return null;
    final outPath = p.join(target.path, safeName);
    final tmpFile = File('$outPath.tmp');
    await tmpFile.writeAsBytes(bytes, flush: true);
    await tmpFile.rename(outPath);
    return outPath;
  } catch (_) {
    return null;
  }
}

/// Returns a short human-readable label for the default OS Downloads folder.
Future<String?> defaultDownloadsFolderLabel() async {
  try {
    final dir = await getDownloadsDirectory();
    return dir?.path;
  } catch (_) {
    return null;
  }
}
