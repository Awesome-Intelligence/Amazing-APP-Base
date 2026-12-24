import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit_io.dart';

void main() {
  group('MarkdownBackupService', () {
    late Directory temp;
    late Directory data;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('kit_backup_test_');
      data = Directory('${temp.path}/TraceData')..createSync(recursive: true);
      Directory('${data.path}/goals').createSync();
      File('${data.path}/goals/a.md').writeAsStringSync('---\nid: "a"\n---\n目标 A');
      File('${data.path}/.hidden').writeAsStringSync('不要导出');
    });

    tearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });

    test('导出 ZIP 跳过隐藏文件，保持目录结构', () async {
      final service = MarkdownBackupService(data);
      final zip = await service.exportZip();
      final entries = ZipArchive.decode(
        Uint8List.sublistView(await zip.readAsBytes()),
      );
      expect(entries.length, 1);
      expect(entries.first.path, 'goals/a.md');
      expect(utf8.decode(entries.first.data), contains('目标 A'));
    });

    test('恢复前先备份旧目录，再覆盖写入', () async {
      final service = MarkdownBackupService(data);
      final zip = await service.exportZip();

      // 修改当前内容后恢复
      File('${data.path}/goals/a.md').writeAsStringSync('已被改坏');
      final backup = Directory('${temp.path}/pre_restore');
      final count = await service.restoreZip(zip, backupDir: backup);

      expect(count, 1);
      expect(File('${backup.path}/goals/a.md').readAsStringSync(), '已被改坏');
      expect(File('${data.path}/goals/a.md').readAsStringSync(), contains('目标 A'));
    });
  });
}
