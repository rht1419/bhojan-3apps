import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:typed_data';

import 'web_file_tools.dart';

Future<PickedWebFile?> pickCsvFile() async {
  final input = html.FileUploadInputElement()..accept = '.csv,text/csv';
  final completer = Completer<PickedWebFile?>();

  input.onChange.listen((_) {
    final file = input.files?.isNotEmpty == true ? input.files!.first : null;
    if (file == null) {
      completer.complete(null);
      return;
    }

    final reader = html.FileReader();
    reader.readAsArrayBuffer(file);
    reader.onLoadEnd.listen((_) {
      final result = reader.result;
      if (result is ByteBuffer) {
        completer.complete(
          PickedWebFile(
            name: file.name,
            bytes: Uint8List.view(result),
          ),
        );
      } else if (result is Uint8List) {
        completer.complete(
          PickedWebFile(
            name: file.name,
            bytes: Uint8List.fromList(result),
          ),
        );
      } else if (result is List<int>) {
        completer.complete(
          PickedWebFile(
            name: file.name,
            bytes: Uint8List.fromList(result),
          ),
        );
      } else {
        completer.complete(null);
      }
    });
  });

  input.click();
  return completer.future;
}

void downloadTextFile(String filename, String content) {
  final bytes = utf8.encode(content);
  final blob = html.Blob([bytes], 'text/csv;charset=utf-8');
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..download = filename
    ..style.display = 'none';

  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  html.Url.revokeObjectUrl(url);
}

void openInBrowser(String url) {
  html.window.open(url, '_blank');
}




