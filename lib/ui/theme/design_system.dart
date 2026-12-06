/// UI 几何令牌：间距 / 圆角 / 描边 / 图标 / 控件高度
///
/// 规范正文与组件选型表见 `.project_status/components.md` 的「UI 设计规范」；
/// 可视对照走渲染样张：`test/design_render_test.dart` 出 PNG 到 `tmp/design_shots/`
///
/// 职责边界：本文件只管几何；颜色一律取 `AppColors`，文字一律取 `textTheme` 的语义名
library;

import 'package:flutter/material.dart';

import '../../util/io/os.dart';

/// 间距刻度：`inline` 只用于行内微调，其余都是 4 的倍数
abstract final class AppSpacing {
  /// 2 图标与文字的间隙、徽标内衬
  static const double inline = 2;

  /// 4 紧邻的同类元素、控件的紧凑内衬
  static const double tight = 4;

  /// 8 同一组内的元素之间
  static const double related = 8;

  /// 12 组与组之间、标题到内容
  static const double group = 12;

  /// 16 区块之间、卡片内衬
  static const double section = 16;

  /// 24 页面内的大块之间、页面横向内衬
  static const double block = 24;

  /// 32 空态与大块留白
  static const double page = 32;
}

/// 圆角刻度：三档收拢（8 / 12 / 16），仅微徽标保留 4 或胶囊
abstract final class AppRadius {
  /// 4 微徽标特例（仅 CuBadge / 状态小标签）
  static const double badge = 4;

  /// 8 控件级：全仓按钮 / 顶栏窗控 / 输入框 / 下拉 / 分段器 / 可点列表行
  static const double control = 8;

  /// 8 条目级：瓦片 / 菜单项 / 面板模块（与控件级统一）
  static const double item = 8;

  /// 12 面板级：卡片 / 对话框 / 浮层 / Feedback 提示卡
  static const double panel = 12;

  /// 16 容器级：页面主区外壳 / 底部菜单顶部双角 / 首屏
  static const double container = 16;

  /// 胶囊 / 圆形
  static const double pill = 999;

  static const BorderRadius badgeShape = BorderRadius.all(
    Radius.circular(badge),
  );
  static const BorderRadius controlShape = BorderRadius.all(
    Radius.circular(control),
  );
  static const BorderRadius itemShape = BorderRadius.all(Radius.circular(item));
  static const BorderRadius panelShape = BorderRadius.all(
    Radius.circular(panel),
  );
  static const BorderRadius containerShape = BorderRadius.all(
    Radius.circular(container),
  );
}

/// 描边宽度：只有这两档，对话框那套「顶粗两侧细」不手写，取对话框组件给的壳
abstract final class AppBorderWidth {
  /// 1 常规描边、分隔、描边进度轨道
  static const double hairline = 1;

  /// 2 聚焦 / 选中 / 输入框这类需要点出来的状态
  static const double emphasis = 2;
}

/// 图标尺寸：与同一行的文字角色搭配着取
abstract final class AppIconSize {
  /// 16 行内：标签旁、紧凑说明行
  static const double inline = 16;

  /// 20 条目：按钮图标、列表项图标
  static const double item = 20;

  /// 24 常规：导航栏、顶栏工具、独立图标按钮
  static const double normal = 24;

  /// 32 大：卡片头部、次级空态
  static const double large = 32;

  /// 48 特大：空态主图、头像位
  static const double hero = 48;
}

/// 控件高度：全仓按钮三档（28 / 36 / 44），同行控件强制同档
abstract final class AppControlHeight {
  /// 28 紧凑档：顶栏全部按钮（返回 / 任务入口 / 最小化 / 关闭）、卡片角标小钮、行内次级小钮
  static const double compact = 28;

  /// 28 纯图标小钮别名（与 compact 统一）
  static const double iconButton = compact;

  /// 36 常规默认档：全仓标准按钮、图标按钮、弹窗底栏按钮（与输入框/下拉/分段器齐平）
  static const double standard = 36;

  /// 44 大主行动档：仅限全页唯一核心主行动（如主页「启动游戏」）
  static const double large = 44;

  /// 48 列表项与触控目标的下限
  static const double item = 48;
}

/// 窗口断点：决定外壳走桌面式左栏还是竖屏底部导航
abstract final class AppBreakpoints {
  /// 600 桌面窗口收窄到紧凑外壳的宽度阈值；默认窗口 880 不触发
  static const double desktopCompactWidth = 600;

  /// 标准横屏窗口尺寸（桌面默认）
  static const Size standardLandscapeSize = Size(880, 495);

  /// 标准竖屏窗口尺寸
  ///
  /// 取 360×720（1:2）：比 9:20 的 360×800 矮一截，常见笔记本（768 / 720 逻辑高）
  /// 也放得下，不用把窗口顶到屏幕外
  static const Size standardPortraitSize = Size(360, 720);

  /// 宽屏窗口尺寸：与侧栏 1280 展开阈值一致
  static const Size standardWideSize = Size(1280, 720);

  /// 宽屏窗口判定阈值：窗口宽度达到它按宽屏窗口算（侧栏同步展开）
  static const double wideWindowWidth = 1280;

  /// 当前窗口是否走竖屏 / 紧凑外壳
  ///
  /// 桌面端看宽度，移动端看宽高比：手机上竖屏触发、横屏自动回到左栏布局
  static bool isPortraitLayout(Size size) {
    if (isMobile) return size.width < size.height;
    return size.width < desktopCompactWidth;
  }
}

/// 磨砂玻璃高斯模糊半径刻度
abstract final class AppBlur {
  /// 12 极轻磨砂（角落小工具栏等）
  static const double subtle = 12;

  /// 16 卡片级磨砂（看板卡）
  static const double panel = 16;

  /// 20 浮层级磨砂（底部启动区 / 浮层）
  static const double overlay = 20;
}
