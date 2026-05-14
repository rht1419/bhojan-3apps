import 'dart:typed_data';

import 'web_file_tools_stub.dart'
    if (dart.library.html) 'web_file_tools_web.dart' as impl;

class PickedWebFile {
  final String name;
  final Uint8List bytes;

  const PickedWebFile({
    required this.name,
    required this.bytes,
  });
}

Future<PickedWebFile?> pickCsvFile() => impl.pickCsvFile();

void downloadTextFile(String filename, String content) =>
    impl.downloadTextFile(filename, content);

void openInBrowser(String url) => impl.openInBrowser(url);




