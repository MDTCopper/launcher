import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/material.dart';

/// 帮助页条目锚点：供设置页各处的 `?` 按钮直达对应解释卡片
enum HelpAnchor {
  artBackend,
  jvmBackend,
  glRenderer,
  angle,
  jvmArgs,
  extraArgs,
  logging,
}

/// 帮助页跳转协调器：支持从任意页面（或设置页内部 tab）直达并高亮指定条目
class HelpNavigation {
  HelpNavigation._();

  static const String routeKey = '/setting/help';

  /// 待定位的锚点；`SettingPage` 与 `HelpPage` 监听该信号以切换分页并滚动高亮
  static final ValueNotifier<HelpAnchor?> pendingAnchor =
      ValueNotifier<HelpAnchor?>(null);

  /// 跳转到帮助页并定位到 [anchor]
  static void open(BuildContext context, HelpAnchor anchor) {
    pendingAnchor.value = anchor;
    // 如果当前不在设置页路由栈顶（例如在二级运行环境页里），推入帮助页路由
    final currentRouteName = ModalRoute.of(context)?.settings.name;
    if (currentRouteName != routeKey &&
        currentRouteName != '/setting' &&
        currentRouteName != '/setting/launch_setting' &&
        currentRouteName != '/setting/game_setting' &&
        currentRouteName != '/setting/personalized_setting' &&
        currentRouteName != '/setting/other_setting' &&
        currentRouteName != '/setting/about') {
      Navigator.of(context).pushNamed(routeKey);
    }
  }

  /// 消费当前待定位锚点（防止重复滚动）
  static HelpAnchor? consumePending() {
    final anchor = pendingAnchor.value;
    if (anchor != null) {
      pendingAnchor.value = null;
    }
    return anchor;
  }
}

/// 可复用的「?」帮助跳转按钮：点击后直达帮助页对应条目
class HelpLinkButton extends StatelessWidget {
  const HelpLinkButton({
    super.key,
    required this.anchor,
    this.tooltip,
    this.size = 20,
    this.iconSize = 15,
  });

  final HelpAnchor anchor;
  final String? tooltip;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final button = Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(size),
        onTap: () => HelpNavigation.open(context, anchor),
        child: SizedBox(
          width: size + 6,
          height: size + 6,
          child: Center(
            child: Icon(
              CuIcons.helpCircle,
              size: iconSize,
              color: colors.itemHint,
            ),
          ),
        ),
      ),
    );
    if (tooltip == null || tooltip!.isEmpty) return button;
    return Tooltip(
      message: tooltip!,
      waitDuration: const Duration(milliseconds: 350),
      child: button,
    );
  }
}
