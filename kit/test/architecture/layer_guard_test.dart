import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 分工门禁在常规测试里也跑一遍 —— 和 `scripts/checks/layer_guard.sh`
/// （`ci.sh verify` 自动发现）共用同一份 Python 规则，避免两套实现分叉。
///
/// 这个测试放在底座 `kit/` 里：下游删掉 `scripts/checks/layer_guard.py`
/// 会让这里直接红，而不是静默放行。
void main() {
  test('分工门禁：应用层只用公开入口、底座无业务词、底座不反依赖 app', () {
    final root = _findRepoRoot();
    final script = File('${root.path}/scripts/checks/layer_guard.py');
    expect(
      script.existsSync(),
      isTrue,
      reason: '缺少分工门禁脚本 ${script.path}；底座门禁不能被删',
    );

    final python = _findPython();
    if (python == null) {
      markTestSkipped('本机没有 python3/python，跳过分工门禁；ci.sh verify 兜底');
      return;
    }

    final result = Process.runSync(python, [script.path, '--root', root.path]);
    expect(
      result.exitCode,
      0,
      reason: '分工门禁失败：\n${result.stdout}\n${result.stderr}',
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

String? _findPython() {
  for (final candidate in const ['python3', 'python']) {
    try {
      final result = Process.runSync(candidate, const ['--version']);
      if (result.exitCode == 0) return candidate;
    } on ProcessException {
      // 试下一个候选
    }
  }
  return null;
}
