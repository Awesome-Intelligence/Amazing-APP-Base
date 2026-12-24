import 'package:kit_agent/kit_agent.dart';
import 'package:test/test.dart';

void main() {
  group('AIOutputCleaner', () {
    test('剥掉代码围栏和语言标记', () {
      expect(
        AIOutputCleaner.clean('```markdown\n已完成目标\n```'),
        '已完成目标',
      );
      expect(
        AIOutputCleaner.unwrappingCodeFences('```json ["a"] ```'),
        '["a"]',
      );
    });

    test('去掉模型泄漏的特殊标记', () {
      expect(
        AIOutputCleaner.strippingSpecialTokens('好了</s><|im_end|><think>'),
        '好了',
      );
    });

    test('回抄的「输入：」整行丢掉，「输出：」只剥标签', () {
      expect(
        AIOutputCleaner.strippingOutputLabels('输入：今天很累\n输出：注意休息'),
        '注意休息',
      );
    });

    test('成对外层引号才剥，内部有同种引号不剥', () {
      expect(AIOutputCleaner.unwrappingOuterQuotes('「已完成」'), '已完成');
      expect(
        AIOutputCleaner.unwrappingOuterQuotes('「他说「好」」'),
        '「他说「好」」',
      );
    });

    test('重复段落只留一份（忽略 Markdown 标记差异）', () {
      expect(
        AIOutputCleaner.removingDuplicateBlocks(
          '- **下阶段关注**：睡眠\n\n> **下阶段关注**：睡眠',
        ),
        '- **下阶段关注**：睡眠',
      );
    });

    test('按需去表格与字段名回抄行', () {
      final text = '标题：完成马拉松\n| a | b |\n正文不错';
      expect(
        AIOutputCleaner.clean(
          text,
          removeTables: true,
          echoLabels: const ['标题'],
        ),
        '正文不错',
      );
    });

    test('ChatLog 在整轮结束时清洗气泡，流式阶段不动', () {
      final log = ChatLog();
      log.onEvent(const AgentEventText('```markdown\n今日复盘\n```'));
      expect(
        (log.messages.last as AssistantChatMessage).text,
        '```markdown\n今日复盘\n```',
      );
      log.onEvent(const AgentEventResult('今日复盘'));
      expect((log.messages.last as AssistantChatMessage).text, '今日复盘');
      log.dispose();
    });
  });
}
