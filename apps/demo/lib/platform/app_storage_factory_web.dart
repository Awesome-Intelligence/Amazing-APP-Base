import 'app_storage.dart';

/// Web：没有文件系统，全部退化成内存实现。
///
/// 代价是刷新页面后待办 / 通知 / 引导 / 会员 / 聊天记录都会丢 ——
/// 要跨刷新保留就自己实现一个基于 `window.localStorage` 的后端
/// （和检查更新状态的落盘同一套路）。
Future<AppStorage> createAppStorage() async => AppStorage.memory();
