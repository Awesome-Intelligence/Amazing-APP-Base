import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// E1 源码扫描门禁负例测试：故意违规必须真的被拦下。
///
/// 规则实现只有一份：`scripts/checks/layer_guard.py`（`ci.sh verify` 自动发现 +
/// 常规 `flutter test` 同跑）。这里用临时 fixture 树验证三条 UI 规则：
/// - ui-material-primitive：Material 原语未标 `// ui:allow-raw: 理由`
/// - ui-page-background：整页底色不是既定 token
/// - token-no-revive：已删除 token（Mono/Notion/MacOS 预设）复活
void main() {
  late Directory temp;
  late String python;

  setUpAll(() {
    python = _findPython();
  });

  setUp(() {
    temp = Directory.systemTemp.createTempSync('kit_ui_guard_test_');
    // 最小仓库骨架：layer_guard 要扫 apps/*/lib、kit/lib 等目录。
    Directory('${temp.path}/apps/demo/lib').createSync(recursive: true);
    Directory('${temp.path}/kit/lib').createSync(recursive: true);
    Directory('${temp.path}/scripts/checks').createSync(recursive: true);
  });

  tearDown(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  String scriptPath() {
    final repoRoot = _findRepoRoot();
    return '${repoRoot.path}/scripts/checks/layer_guard.py';
  }

  ProcessResult runGuard() =>
      Process.runSync(python, [scriptPath(), '--root', temp.path]);

  void writeApp(String name, String content) {
    File('${temp.path}/apps/demo/lib/$name').writeAsStringSync(content);
  }

  void writeKit(String name, String content) {
    File('${temp.path}/kit/lib/$name').writeAsStringSync(content);
  }

  test('干净 fixture 通过三条 UI 规则', () {
    writeApp('page.dart', '''
import 'package:material_ui/material_ui.dart';
Widget build() => Scaffold(
  backgroundColor: Colors.transparent,
  body: Text('ok'),
);
''');
    writeKit('theme.dart', 'const int ok = 1;\n');
    final result = runGuard();
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(result.stdout, contains('应用层 1 个 lib 文件无未豁免 Material 原语'));
  });

  test('负例：未标豁免的 Material 原语被拦', () {
    writeApp('bad.dart', '''
Widget build() => ListTile(title: Text('x'));
''');
    final result = runGuard();
    expect(result.exitCode, 1);
    expect(result.stdout, contains('ui-material-primitive'));
    expect(result.stdout, contains('ListTile'));
  });

  test('负例：写了 ui:allow-raw 但没写理由仍被拦', () {
    writeApp('bad.dart', '''
Widget build() => ListTile( // ui:allow-raw:
  title: Text('x'),
);
''');
    final result = runGuard();
    expect(result.exitCode, 1);
    expect(result.stdout, contains('ui-material-primitive'));
    expect(result.stdout, contains('必须写明理由'));
  });

  test('正例：写了 ui:allow-raw 且带理由则放行', () {
    writeApp('ok.dart', '''
Widget build() => ListTile( // ui:allow-raw: 地图页小条沿用 ListTile
  title: Text('x'),
);
''');
    final result = runGuard();
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });

  test('负例：整页底色写死 Colors.red 被拦', () {
    writeApp('bad_bg.dart', '''
Widget build() => Scaffold(backgroundColor: Colors.red, body: Text('x'));
''');
    final result = runGuard();
    expect(result.exitCode, 1);
    expect(result.stdout, contains('ui-page-background'));
    expect(result.stdout, contains('Colors.red'));
  });

  test('负例：整页底色直接 Color(0x...) 被拦', () {
    writeApp('bad_bg2.dart', '''
Widget build() => Scaffold(
  backgroundColor: const Color(0xFFFFFFFF),
  body: Text('x'),
);
''');
    final result = runGuard();
    expect(result.exitCode, 1);
    expect(result.stdout, contains('ui-page-background'));
    expect(result.stdout, contains('Color'));
  });

  test('正例：整页底色用既定 token 放行（含条件表达式）', () {
    writeApp('ok_bg.dart', '''
Widget build(bool ios26, ThemeTokens tokens) => Scaffold(
  backgroundColor: ios26 ? Colors.transparent : tokens.extras.background,
  body: Text('x'),
);
''');
    final result = runGuard();
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });

  test('负例：已删除 token ThemeStyle.mono / Mono.primaryLight 复活被拦', () {
    writeApp('revive_style.dart', '''
const s = ThemeStyle.mono;
''');
    var result = runGuard();
    expect(result.exitCode, 1);
    expect(result.stdout, contains('token-no-revive'));
    expect(result.stdout, contains('ThemeStyle.mono'));

    // 换成 kit 源码里复活旧色板常量也一样被拦。
    writeApp('revive_style.dart', 'const int ok = 1;\n');
    writeKit('revive_color.dart', 'const c = Mono.primaryLight;\n');
    result = runGuard();
    expect(result.exitCode, 1);
    expect(result.stdout, contains('token-no-revive'));
    expect(result.stdout, contains('Mono'));
  });

  test('注释里提到已删除 token 不算违规（只扫代码）', () {
    writeKit(
      'note.dart',
      '// 旧版 Mono / Notion / MacOS 已移除\nconst int ok = 1;\n',
    );
    final result = runGuard();
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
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

  test('负例：应用层自画图标（IconData 构造）被拦', () {
    writeApp('bad_icon.dart', """
const icon = IconData(0xe000, fontFamily: 'x');
""");
    final result = runGuard();
    expect(result.exitCode, 1);
    expect(result.stdout, contains('ui-raw-icon'));
    expect(result.stdout, contains('IconData'));
  });

  test('正例：应用层写 ui:allow-raw 理由后允许图标例外', () {
    writeApp('ok_icon.dart', """
const icon = IconData(0xe000, fontFamily: 'x'); // ui:allow-raw: 平台专属图标
""");
    final result = runGuard();
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });

  test('负例：应用层 Container/BoxDecoration 自调灰底被拦', () {
    writeApp('bad_surface.dart', """
Widget build() => Container(
  decoration: BoxDecoration(color: const Color(0xFFF2F2F7)),
  child: const SizedBox.shrink(),
);
""");
    final result = runGuard();
    expect(result.exitCode, 1);
    expect(result.stdout, contains('ui-raw-surface'));
    expect(result.stdout, contains('Color(0xFFF2F2F7)'));
  });

  test('负例：Material(color: Colors.grey) 被拦；Colors.transparent 放行', () {
    writeApp('bad_material.dart', """
Widget build() => Material(color: Colors.grey, child: const SizedBox.shrink());
""");
    final result = runGuard();
    expect(result.exitCode, 1);
    expect(result.stdout, contains('ui-raw-surface'));
    expect(result.stdout, contains('Colors.grey'));

    writeApp('bad_material.dart', """
Widget build() => Material(color: Colors.transparent, child: const SizedBox.shrink());
""");
    final ok = runGuard();
    expect(ok.exitCode, 0, reason: '${ok.stdout}\n${ok.stderr}');
  });

  test('正例：表面颜色读 tokens / scheme 放行；带理由 allow-raw 放行', () {
    writeApp('ok_surface.dart', """
Widget build(BuildContext context, ThemeTokens tokens) => Container(
  decoration: BoxDecoration(color: tokens.ios26Surfaces.cardBackground),
  child: const SizedBox.shrink(),
);
Widget build2(ThemeTokens tokens) => Container(
  color: const Color(0xFF1C1C1E), // ui:allow-raw: 图标插画底
  child: const SizedBox.shrink(),
);
""");
    final result = runGuard();
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });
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
  fail('本机没有 python3/python，无法运行源码门禁负例测试');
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
  fail('找不到仓库根；当前目录：${Directory.current.path}');
}
