import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'backup_file_gateway_base.dart';

/// 原生通道实现：Android / iOS / macOS 的 Runner 里注册 `demo/backup`。
class MethodChannelBackupFileGateway implements BackupFileGateway {
  const MethodChannelBackupFileGateway();

  static const _channel = MethodChannel('demo/backup');

  @override
  Future<String?> saveExport({
    required String fileName,
    required String content,
  }) async {
    try {
      // 原生返回保存位置；用户取消时返回 null（不能当成导出成功）。
      return await _channel.invokeMethod<String>(
        'saveFile',
        {'fileName': fileName, 'content': content},
      );
    } on MissingPluginException {
      // 没接原生通道的桌面（Linux / Windows）：退化为写到文档目录。
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$fileName');
      await file.writeAsString(content);
      return file.path;
    }
  }

  @override
  Future<String?> pickImport() async {
    try {
      return await _channel.invokeMethod<String>('pickFile');
    } on MissingPluginException {
      return null;
    }
  }
}

BackupFileGateway createBackupFileGateway() =>
    const MethodChannelBackupFileGateway();
