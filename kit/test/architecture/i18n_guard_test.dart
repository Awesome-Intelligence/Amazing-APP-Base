import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// R10 文案门禁负例测试：硬编码中文必须真的被拦下，注释 / 日志 / 断言 / 异常 /
/// 测试数据 / 白名单基线的边界也一起钉住。
///
/// 规则实现只有一份：`scripts/checks/layer_guard.py`（`ci.sh verify` 自动发现 +
/// 常规 `flutter test` 同跑）。
void main() {
  late Directory temp;
  late String python;

  setUpAll(() {
    python = _findPython();
  });

  setUp(() {
    temp = Directory.systemTemp.createTempSync('kit_i18n_guard_test_');
    Directory('${temp.path}/apps/demo/lib').createSync(recursive: true);
    Directory('${temp.path}/kit/lib').createSync(recursive: true);
    Directory('${temp.path}/scripts/checks').createSync(recursive: true);
  });

  tearDown(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  String scriptPath() =>
      '${_findRepoRoot().path}/scripts/checks/layer_guard.py';

  ProcessResult runGuard() =>
      Process.runSync(python, [scriptPath(), '--root', temp.path]);

  void writeApp(String name, String content) {
    final file = File('${temp.path}/apps/demo/lib/$name');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(content);
  }

  void writeWhitelist(String content) {
    File('${temp.path}/scripts/checks/i18n-guard-whitelist.tsv')
        .writeAsStringSync(content);
  }

  test('干净 fixture 通过（无中文界面文案）', () {
    writeApp('page.dart', """
Widget build() => Text('ok');
""");
    final result = runGuard();
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(result.stdout, contains('硬编码中文 0 行'));
  });

  test('负例：界面里硬编码中文文案被拦', () {
    writeApp('bad.dart', """
Widget build() => Text('硬编码文案');
""");
    final result = runGuard();
    expect(result.exitCode, 1);
    expect(result.stdout, contains('hardcoded-zh'));
    expect(result.stdout, contains('硬编码文案'));
  });

  test('负例：raw 字符串 / 多行字符串 / 含 // 的字符串里的中文也被拦', () {
    writeApp('bad_strings.dart', r"""
const a = r'原始中文';
const b = '''
多行中文
''';
const c = 'https://example.com/路径';
""");
    final result = runGuard();
    expect(result.exitCode, 1);
    expect(result.stdout, contains('原始中文'));
    expect(result.stdout, contains('多行中文'));
    expect(result.stdout, contains('路径'));
  });

  test('注释 / 日志 / 断言 / 异常信息里的中文不算违规', () {
    writeApp('ok_dev_text.dart', """
// 注释里的中文不算
/* 块注释里的中文也不算 */
Widget build() => Column(children: [
  Text('ok'),
]);
void log() {
  debugPrint('调试中文');
  print('打印中文');
  KitLog.app.warning(
    '多行日志中文',
  );
  assert(true, '断言中文');
  throw const BackupFormatException('异常中文');
}
""");
    final result = runGuard();
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });

  test('正例：// i18n:allow: 理由 放行；缺理由仍被拦', () {
    writeApp('ok_allow.dart', """
const name = '示例数据'; // i18n:allow: 测试夹具
""");
    var result = runGuard();
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');

    writeApp('ok_allow.dart', """
const name = '示例数据'; // i18n:allow:
""");
    result = runGuard();
    expect(result.exitCode, 1);
    expect(result.stdout, contains('必须写明理由'));
  });

  test('正例：lib/i18n/ 下的文案定义文件不算硬编码', () {
    writeApp('i18n/demo_strings.dart', """
class DemoStrings {
  static const title = '界面文案定义';
}
""");
    final result = runGuard();
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });

  test('白名单：无 max 整文件豁免；有 max 时超过基线（新增）即失败', () {
    writeApp('legacy.dart', """
const a = '存量一';
const b = '存量二';
""");
    writeWhitelist('apps/demo/lib/legacy.dart\thardcoded-zh\t存量待迁移\tmax=2\n');
    var result = runGuard();
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');

    // 新增一行硬编码 → 超过基线，变红。
    writeApp('legacy.dart', """
const a = '存量一';
const b = '存量二';
const c = '新增硬编码';
""");
    result = runGuard();
    expect(result.exitCode, 1);
    expect(result.stdout, contains('超过存量基线'));
    expect(result.stdout, contains('新增硬编码'));

    // 无 max：整文件豁免（迁移中的粗粒度登记）。
    writeWhitelist('apps/demo/lib/legacy.dart\thardcoded-zh\t存量待迁移\n');
    result = runGuard();
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });

  test('白名单格式错误（缺理由 / 未知规则 / 非法第四列）直接失败', () {
    writeApp('legacy.dart', "const a = '存量';\n");
    writeWhitelist('apps/demo/lib/legacy.dart\thardcoded-zh\t\n');
    var result = runGuard();
    expect(result.exitCode, 1);
    expect(result.stdout, contains('理由必填'));

    writeWhitelist('apps/demo/lib/legacy.dart\tother-rule\t理由\n');
    result = runGuard();
    expect(result.exitCode, 1);
    expect(result.stdout, contains('未知规则'));

    writeWhitelist('apps/demo/lib/legacy.dart\thardcoded-zh\t理由\tfoo=1\n');
    result = runGuard();
    expect(result.exitCode, 1);
    expect(result.stdout, contains('第四列只支持 max=N'));
  });

  test('--i18n-inventory 输出清单与总数', () {
    writeApp('a.dart', "const a = '中文';\nconst b = '中文2';\n");
    writeApp('b.dart', "const c = 'ok';\n");
    final result = Process.runSync(python, [
      scriptPath(),
      '--root',
      temp.path,
      '--i18n-inventory',
    ]);
    expect(result.exitCode, 0);
    expect(result.stdout, contains('apps/demo/lib/a.dart\t2'));
    expect(result.stdout, contains('# total\t2'));
  });

  test('真实仓库通过全部门禁', () {
    final repoRoot = _findRepoRoot();
    final result = Process.runSync(python, [
      '${repoRoot.path}/scripts/checks/layer_guard.py',
      '--root',
      repoRoot.path,
    ]);
    expect(
      result.exitCode,
      0,
      reason: '源码门禁失败：\n${result.stdout}\n${result.stderr}',
    );
  });
}

Directory _findRepoRoot() {
  var dir = Directory.current.absolute;
  for (var i = 0; i < 8; i++) {
    final pubspec = File('${dir.path}/pubspec.yaml');
    final hasKit = Directory('${dir.path}/kit').existsSync();
    if (pubspec.existsSync() && hasKit) {
      final text = pubspec.readAsStringSync();
      if (text.contains('workspace:')) return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  fail(
    '找不到仓库根（含 workspace: pubspec.yaml 与 kit/ 的目录）；'
    '当前目录：${Directory.current.path}',
  );
}

String _findPython() {
  for (final candidate in const ['python3', 'python']) {
    try {
      final result = Process.runSync(candidate, const ['--version']);
      if (result.exitCode == 0) return candidate;
    } on ProcessException {
      // 试下一个候选
    }
  }
  throw StateError('本机没有 python3/python，无法跑门禁测试');
}
