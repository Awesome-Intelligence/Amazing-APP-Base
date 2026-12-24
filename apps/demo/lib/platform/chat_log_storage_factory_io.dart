import 'dart:io';

import 'package:kit/kit.dart';
import 'package:kit/kit_io.dart';
import 'package:path_provider/path_provider.dart';

/// 移动端 / 桌面：落到 app 私有目录下的独立文件。
///
/// 单独一个文件，不能和设置 / 更新状态共用一个 backend ——
/// 单文件后端是整份覆盖，共用会把别人的数据冲掉。
Future<StorageBackend> createChatHistoryStorage() async {
  final Directory dir = await getApplicationSupportDirectory();
  return FileStorageBackend(
    '${dir.path}${Platform.pathSeparator}chat-history.json',
  );
}
