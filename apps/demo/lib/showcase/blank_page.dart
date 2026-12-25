import 'package:material_ui/material_ui.dart';

/// 预留的空页签。
///
/// 第三个分支留给以后的新模块 —— 底栏目前不显示它，所以用户进不来。
/// 分支先留着，路由就位；加底栏项时只要改一处。
class BlankPage extends StatelessWidget {
  const BlankPage({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(body: SizedBox.shrink());
}
