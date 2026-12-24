import 'dart:io';
import 'dart:typed_data';

import 'zip_archive.dart';

/// Markdown 数据目录的 ZIP 备份 / 恢复。
///
/// 对应 iOS 版 `MarkdownBackupService.swift` + `MarkdownStorage.md` 第 4 节：
/// - 导出：打包目录下所有非隐藏文件，保持相对路径与目录结构；
/// - 恢复：**先完整备份当前目录**到 `<root.parent>/<backupDir>`，再用 ZIP 内容覆盖；
/// - 覆盖式写入，不删除 ZIP 里没有的旧文件 —— 避免恢复半包时误删用户新数据；
/// - [ZipArchive] 已拒绝绝对路径与 `..` 穿越，恢复不会写出目录之外。
class MarkdownBackupService {
  MarkdownBackupService(this.root);

  /// 数据根目录（如 `Documents/TraceData`）。
  final Directory root;

  /// 导出成 ZIP 文件，返回生成的文件；默认落在 root 的同级目录。
  Future<File> exportZip({String? outputPath, bool deflate = true}) async {
    if (!await root.exists()) {
      throw const FileSystemException('数据目录不存在');
    }
    final entries = <ZipEntry>[];
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      if (_isHiddenPath(entity.path, root.path)) continue;
      final relative = entity.path
          .substring(root.path.length)
          .replaceAll('\\', '/')
          .replaceFirst(RegExp(r'^/'), '');
      if (relative.isEmpty) continue;
      entries.add(
        ZipEntry(
          path: relative,
          data: Uint8List.sublistView(await entity.readAsBytes()),
        ),
      );
    }
    final target = outputPath ??
        '${root.parent.path}${Platform.pathSeparator}'
        'kit-backup-${DateTime.now().millisecondsSinceEpoch}.zip';
    final file = File(target);
    await file.writeAsBytes(ZipArchive.encode(entries, deflate: deflate));
    return file;
  }

  /// 从 ZIP 恢复：先备份当前目录，再覆盖写入，返回恢复的文件数。
  Future<int> restoreZip(
    File zipFile, {
    Directory? backupDir,
  }) async {
    final entries = ZipArchive.decode(
      Uint8List.sublistView(await zipFile.readAsBytes()),
    );
    await backupNow(backupDir: backupDir);
    for (final entry in entries) {
      final target = File('${root.path}${Platform.pathSeparator}${entry.path}');
      await target.parent.create(recursive: true);
      await target.writeAsBytes(entry.data);
    }
    return entries.length;
  }

  /// 把当前数据目录完整复制到备份位置，返回备份目录。
  Future<Directory> backupNow({Directory? backupDir}) async {
    final target = backupDir ??
        Directory(
          '${root.parent.path}${Platform.pathSeparator}'
          'kit-backup-${DateTime.now().millisecondsSinceEpoch}',
        );
    if (await target.exists()) {
      throw FileSystemException('备份目录已存在', target.path);
    }
    if (!await root.exists()) {
      await target.create(recursive: true);
      return target;
    }
    await _copyDirectory(root, target);
    return target;
  }

  static bool _isHiddenPath(String fullPath, String rootPath) {
    final relative = fullPath.substring(rootPath.length).replaceAll('\\', '/');
    return relative
        .split('/')
        .any((segment) => segment.isNotEmpty && segment.startsWith('.'));
  }

  static Future<void> _copyDirectory(Directory from, Directory to) async {
    await to.create(recursive: true);
    await for (final entity in from.list(followLinks: false)) {
      // 目录实体的 uri 可能带尾部斜杠（pathSegments.last 为空），用 path 取名字更稳。
      final name = entity.path
          .split(Platform.pathSeparator)
          .where((s) => s.isNotEmpty)
          .last;
      final dest = '${to.path}${Platform.pathSeparator}$name';
      if (entity is Directory) {
        await _copyDirectory(entity, Directory(dest));
      } else if (entity is File) {
        await entity.copy(dest);
      }
    }
  }
}
