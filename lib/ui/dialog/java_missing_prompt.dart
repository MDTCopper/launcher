import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/dialog/java_download_dialog.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:copper_launcher/util/io/java/java_compat.dart';
import 'package:flutter/material.dart';

///缺 Java 提示：先弹确认弹窗，用户确认后再开「下载 Java」弹窗
///
///[releaseInt] 游戏大版本，用来查推荐的 Java 版本；
///[context] 传自己的 context，不传则取 navigatorKey 的（启动任务没有自己的 context）
///
///确认回调在对话框关闭后执行，可以直接推下载弹窗，不会被这次关闭带走
void showJavaMissingPrompt({required int releaseInt, BuildContext? context}) {
  final targetContext =
      PageKeyProvider.shellKey.currentContext ??
      context ??
      PageKeyProvider.navigatorKey.currentContext;
  if (targetContext == null || !targetContext.mounted) return;

  final recommendedVersion = JavaCompat.recommendedFor(releaseInt);

  CuDialog.show(
    targetContext,
    kind: CuDialogKind.warning,
    title: '缺少 Java',
    message:
        '本机没有找到可用的 Java，游戏无法启动。\n'
        '可以现在下载一个（推荐 Java $recommendedVersion，装好会自动加入列表），'
        '也可以到「设置 - 启动」里手动添加已有的 Java。',
    //纯告知型提示：点遮罩也当取消
    barrierDismissible: true,
    actions: [
      const CuDialogAction(label: '取消'),
      CuDialogAction(
        label: '下载 Java',
        style: CuDialogActionStyle.primary,
        onTap: () {
          showJavaDownloadDialog(
            null,
            recommendedVersion: recommendedVersion,
          );
        },
      ),
    ],
  );
}
