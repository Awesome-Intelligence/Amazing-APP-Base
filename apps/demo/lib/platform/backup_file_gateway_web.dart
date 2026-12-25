import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'backup_file_gateway_base.dart';

/// Web：导出触发浏览器下载，导入用隐藏 `<input type="file">` 选择。
class WebBackupFileGateway implements BackupFileGateway {
  const WebBackupFileGateway();

  @override
  Future<String?> saveExport({
    required String fileName,
    required String content,
  }) async {
    final bytes = utf8.encode(content).toJS;
    final blob = web.Blob(
      <web.BlobPart>[bytes].toJS,
      web.BlobPropertyBag(type: 'application/json'),
    );
    final url = web.URL.createObjectURL(blob);
    final anchor = web.HTMLAnchorElement()
      ..href = url
      ..download = fileName;
    anchor.style.display = 'none';
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    web.URL.revokeObjectURL(url);
    return fileName;
  }

  @override
  Future<String?> pickImport() {
    final completer = Completer<String?>();
    final input = web.HTMLInputElement()
      ..type = 'file'
      ..accept = '.json,application/json';
    input.style.display = 'none';
    web.document.body?.append(input);

    void finish(String? value) {
      input.remove();
      if (!completer.isCompleted) completer.complete(value);
    }

    input.onchange = ((web.Event _) {
      final files = input.files;
      if (files == null || files.length == 0) {
        finish(null);
        return;
      }
      final file = files.item(0);
      if (file == null) {
        finish(null);
        return;
      }
      final reader = web.FileReader();
      reader.onload = ((web.Event _) {
        final result = reader.result;
        finish(result.isA<JSString>() ? (result as JSString).toDart : null);
      }).toJS;
      reader.onerror = ((web.Event _) => finish(null)).toJS;
      reader.readAsText(file);
    }).toJS;

    input.click();
    return completer.future;
  }
}

BackupFileGateway createBackupFileGateway() => const WebBackupFileGateway();
