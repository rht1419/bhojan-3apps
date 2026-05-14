import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'web_file_tools.dart';

Future<PickedWebFile?> pickCsvFile() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['csv'],
    withData: true,
  );
  if (result == null || result.files.isEmpty) return null;
  final file = result.files.first;
  final bytes = file.bytes;
  if (bytes == null) return null;
  return PickedWebFile(
    name: file.name,
    bytes: Uint8List.fromList(bytes),
  );
}

void downloadTextFile(String filename, String content) {
  // Non-web fallback: intentionally no-op.
}

void openInBrowser(String url) {
  // Non-web fallback: intentionally no-op.
}




