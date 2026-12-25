/// 备份文件读写的平台抽象：导出→分享/保存，导入→选文件读内容。
///
/// 平台差异由 `backup_file_gateway.dart` 条件导出；测试注入假实现。
abstract class BackupFileGateway {
  /// 保存 / 分享导出内容；返回保存位置提示（路径或文件名），取消 / 失败返回 null。
  Future<String?> saveExport({
    required String fileName,
    required String content,
  });

  /// 让用户选一个备份文件并返回其文本；取消返回 null。
  Future<String?> pickImport();
}
