/// 写操作的结果：一句话文案 + 可选的撤销令牌。
///
/// 为什么要有这个类型：写操作的结果要同时给两个消费者 ——
/// 人（UI 弹一条提示）和模型（工具返回值）。规矩是**文案只有一份**
/// （见 `rules/CLAUDE.template.md`「逻辑 api 化」），所以两边读同一个 [text]；
/// 撤销令牌只给 UI —— 模型不需要它，也不该靠它改数据。
class ActionResult {
  const ActionResult(this.text, [this.undoToken]);

  /// 只读的结果（没有退路）。
  const ActionResult.text(this.text) : undoToken = null;

  /// 结果文案。人和模型看到的是同一句。
  final String text;

  /// 撤销令牌；为 null 表示这次写操作不可撤销。
  final String? undoToken;

  /// 有没有退路。
  bool get canUndo => undoToken != null && undoToken!.isNotEmpty;

  @override
  String toString() => 'ActionResult($text, undoToken: $undoToken)';
}
