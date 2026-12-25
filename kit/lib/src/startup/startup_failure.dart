/// 启动失败的分类 —— 给错误屏映射「大白话原因」用。
///
/// 分类放在纯 Dart 层，不 import `dart:io`：错误对象可能是
/// `FileSystemException` / `PathProvider` 相关异常 / 插件异常，Web 端也会
/// 跑同一套分类逻辑，所以用类型名 + 关键词兜底，避免不同平台的异常类型差异。
enum StartupFailureKind {
  /// 存储/目录不可用（没权限、路径拿不到、平台通道异常）。
  storageUnavailable,

  /// 本地数据损坏 / 格式不对（JSON 解析失败等）。
  dataCorrupted,

  /// 没归类的意外错误 —— 文案只说「出了点问题，可以再试一次」。
  unknown,
}

/// 把启动阶段抛出的异常归到 [StartupFailureKind]。
///
/// 不抛异常、不依赖具体平台异常类：任何 `Object`（包括 `Error`）都能传进来。
StartupFailureKind classifyStartupFailure(Object error) {
  if (error is StartupFailure) return error.kind;
  if (error is FormatException) return StartupFailureKind.dataCorrupted;

  final typeName = error.runtimeType.toString().toLowerCase();
  final text = error.toString().toLowerCase();

  if (typeName.contains('format') ||
      typeName.contains('json') ||
      text.contains('corrupt') ||
      text.contains('malformed') ||
      text.contains('unexpected character') ||
      text.contains('json') ||
      text.contains('格式') ||
      text.contains('損壞') ||
      text.contains('损坏')) {
    return StartupFailureKind.dataCorrupted;
  }

  if (typeName.contains('filesystem') ||
      typeName.contains('pathaccess') ||
      typeName.contains('pathnotfound') ||
      typeName.contains('pathprovider') ||
      typeName.contains('missingplugin') ||
      typeName.contains('platformexception') ||
      text.contains('permission') ||
      text.contains('denied') ||
      text.contains('no such file') ||
      text.contains('directory') ||
      text.contains('storage') ||
      text.contains('权限') ||
      text.contains('權限') ||
      text.contains('目录') ||
      text.contains('目錄') ||
      text.contains('存储') ||
      text.contains('儲存')) {
    return StartupFailureKind.storageUnavailable;
  }

  return StartupFailureKind.unknown;
}

/// 带分类的启动失败异常（app 层想显式指定原因时用它包一层）。
class StartupFailure implements Exception {
  final StartupFailureKind kind;
  final Object cause;

  const StartupFailure(this.kind, [this.cause = '']);

  @override
  String toString() => 'StartupFailure(${kind.name}): $cause';
}
