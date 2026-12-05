import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:flutter/material.dart';

/// 弹一个只读的日志文件：顶上一行路径，正文用等宽字体铺满可滚动区
///
/// 内容由调用方先读好传进来 —— 文件可能不小，别在 build 里读盘
Future<void> showLogFileDialog(
  BuildContext? context, {
  required String path,
  required String text,
}) {
  final resolved = PageKeyProvider.shellKey.currentContext ?? context;
  final maxHeight = resolved != null
      ? MediaQuery.sizeOf(resolved).height * 0.65
      : null;
  return CuDialog.showPanel<void>(
    context,
    title: '日志文件',
    icon: Icons.article_outlined,
    maxWidth: 620,
    contentMaxHeight: maxHeight,
  actions: const [CuDialogAction<void>(label: '关闭')],
  builder: (dialogContext) {
    final skin = cuSkinOf(dialogContext);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TemplateSpace.sm,
      children: [
        Text(
          path,
          style: TemplateType.caption.copyWith(color: skin.textSecondary),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: skin.sunken,
            borderRadius: BorderRadius.circular(TemplateRadius.control),
            border: Border.all(color: skin.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: SelectableText(
              text,
              style: Theme.of(
                dialogContext,
              ).textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
            ),
          ),
        ),
      ],
    );
  },
  );
}
