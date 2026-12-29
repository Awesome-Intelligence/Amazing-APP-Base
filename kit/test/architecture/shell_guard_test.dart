import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// R11 外壳导航接线门禁测试：只接了主题层 `KitAppShell` 却没接导航层
/// （`KitShell` / `KitAdaptiveShell` / `KitShellRoute`）时，默认 warn 提示、
/// 可配置为 error 失败或 off 关闭。
///
/// 规则实现只有一份：`scripts/checks/layer_guard.py`。
void main() {
  late Directory temp;
  late String python;

  setUpAll(() {
    python = _findPython();
  });

  setUp(() {
    temp = Directory.systemTemp.createTempSync('kit_shell_guard_test_');
    Directory('${temp.path}/apps/demo/lib').createSync(recursive: true);
    Directory('${temp.path}/kit/lib').createSync(recursive: true);
  });

  tearDown(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  String scriptPath() => '${_findRepoRoot().path}/scripts/checks/layer_guard.py';

  ProcessResult runGuard([List<String> extra = const []]) =>
      Process.runSync(python, [scriptPath(), '--root', temp.path, ...extra]);

  void writeApp(String name, String content) {
    final file = File('${temp.path}/apps/demo/lib/$name');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(content);
  }

  test('干净 fixture（用了统一入口 KitShell）不提示', () {
    writeApp('app.dart', '''
Widget build() => KitShell(
  settings: settings,
  navigation: KitShellNavigation(
    destinations: destinations,
    body: const SizedBox(),
  ),
);
''');
    final result = runGuard();
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(result.stdout, isNot(contains('shell-missing-navigation')));
  });

  test('旧两层入口（KitAppShell + KitAdaptiveShell）兼容，不提示', () {
    writeApp('app.dart', '''
Widget build() => KitAppShell(
  settings: settings,
  home: KitAdaptiveShell(destinations: destinations, body: const SizedBox()),
);
''');
    final result = runGuard();
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(result.stdout, isNot(contains('shell-missing-navigation')));
  });

  test('只接主题层 KitAppShell：默认 warn —— 退出码 0 但输出漏接提示', () {
    writeApp('app.dart', '''
Widget build() => KitAppShell(settings: settings, home: const HomePage());
''');
    final result = runGuard();
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(result.stdout, contains('shell-missing-navigation'));
    expect(result.stdout, contains('KitShell'));
  });

  test('--shell-mode error 时升级为失败（退出码 1）', () {
    writeApp('app.dart', '''
Widget build() => KitAppShell(settings: settings, home: const HomePage());
''');
    final result = runGuard(const ['--shell-mode', 'error']);
    expect(result.exitCode, 1, reason: '${result.stdout}\n${result.stderr}');
    expect(result.stdout, contains('shell-missing-navigation'));
  });

  test('--shell-mode off 或环境变量 off 时不检查', () {
    writeApp('app.dart', '''
Widget build() => KitAppShell(settings: settings, home: const HomePage());
''');
    final off = runGuard(const ['--shell-mode', 'off']);
    expect(off.exitCode, 0);
    expect(off.stdout, isNot(contains('shell-missing-navigation')));
    expect(off.stdout, contains('外壳导航接线检查已关闭'));

    final env = Process.runSync(
      python,
      [scriptPath(), '--root', temp.path],
      environment: {'LAYER_GUARD_SHELL_MODE': 'error'},
    );
    expect(env.exitCode, 1, reason: '${env.stdout}\n${env.stderr}');
  });

  test('注释里提到 KitAppShell 不算使用', () {
    writeApp('app.dart', '''
// KitAppShell(settings: settings)
Widget build() => const Text('ok');
''');
    final result = runGuard();
    expect(result.exitCode, 0);
    expect(result.stdout, isNot(contains('shell-missing-navigation')));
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
  fail('找不到仓库根');
}

String _findPython() {
  for (final candidate in const ['python3', 'python']) {
    try {
      final result = Process.runSync(candidate, const ['--version']);
      if (result.exitCode == 0) return candidate;
    } on ProcessException {
      // 试下一个
    }
  }
  fail('找不到 python');
}
