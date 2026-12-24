import 'package:kit/kit.dart';

/// Web：没有文件系统，用内存实现。
///
/// 代价是刷新页面后聊天记录丢失 —— 要跨刷新保留就自己实现一个基于
/// `window.localStorage` 的 `StorageBackend`（和检查更新状态的落盘同一套路）。
Future<StorageBackend> createChatHistoryStorage() async =>
    MemoryStorageBackend();
