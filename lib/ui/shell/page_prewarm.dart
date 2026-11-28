import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/ui/pages/overview/version_select.dart';
import 'package:copper_launcher/ui/pages/overview/version_setting.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// 首屏之后在根 Overlay 里**离屏**搭一次「版本选择 / 版本设置」页
///
/// 目的：debug 构建（VS Code 里 `flutter run`）第一次进这两页会卡一下，实测首帧
/// 比第二次多 200ms 左右——那是 Dart JIT 首次编译这两页的 widget 代码 + 首次文本
/// 布局，和 IO 无关。这里把这次编译/布局挪到启动空闲期：离屏只 build + layout、
/// 不 paint，挂足 900ms 让页内的异步初始化（版本目录离线读取、内存探测）也跑完，
/// 之后整棵子树拆掉；用户第一次点进页面时走的已经是热代码路径
///
/// 只在 debug 下调用（release 没有 JIT 成本，预热还会白占启动 CPU）
class PagePrewarm {
  PagePrewarm._();

  static bool _scheduled = false;
  static bool _done = false;

  /// 是否已经跑过（探针 / 日志用）
  static bool get finished => _done;

  /// 启动后延迟一小会儿再预热：先让首屏和 shell 动画跑完
  static void schedule({
    Duration delay = const Duration(milliseconds: 900),
  }) {
    if (!kDebugMode || _scheduled) return;
    _scheduled = true;
    Future<void>.delayed(delay, () async {
      final navigator = PageKeyProvider.navigatorKey.currentState;
      final overlay = navigator?.overlay;
      if (overlay == null) return;
      await run(overlay);
    });
  }

  /// 供探针复用的离屏树：调用方自己 insert / pump / remove
  @visibleForTesting
  static OverlayEntry buildEntry() {
    final version =
        config.versionOptions.selectedVersion ??
        (config.versionOptions.versionFolds.isEmpty ||
                config.versionOptions.versionFolds.first.versions.isEmpty
            ? null
            : config.versionOptions.versionFolds.first.versions.first);
    return OverlayEntry(
      builder: (_) => IgnorePointer(
        child: Transform.translate(
          offset: const Offset(-12000, -12000),
          child: SizedBox(
            width: 1280,
            height: 720,
            child: _PrewarmNavigator(version: version),
          ),
        ),
      ),
    );
  }

  /// 在给定 Overlay 里离屏构建两页；返回本次预热耗时（毫秒，探针用）
  static Future<int> run(
    OverlayState overlay, {
    Duration settle = const Duration(milliseconds: 900),
  }) async {
    if (_done) return 0;
    _done = true;
    final watch = Stopwatch()..start();
    final entry = buildEntry();
    overlay.insert(entry);
    try {
      // 第一帧：build + layout 两页的静态骨架
      await SchedulerBinding.instance.endOfFrame;
      // 留时间给页内异步初始化落地（版本目录离线读取 / 内存探测 / 图片解码）
      await Future<void>.delayed(settle);
      await SchedulerBinding.instance.endOfFrame;
    } finally {
      entry.remove();
      entry.dispose();
    }
    return watch.elapsedMilliseconds;
  }
}

/// 离屏页用的嵌套 Navigator：让两页各自拿到真正的 ModalRoute（版本设置页要从
/// route arguments 读版本），同时把 PageTopBarScope 补上
class _PrewarmNavigator extends StatelessWidget {
  const _PrewarmNavigator({required this.version});

  final Mindustry? version;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Navigator(
      pages: [
        MaterialPage(
          name: '/version_select',
          child: _wrap(context, theme, const VersionSelectPage()),
        ),
        if (version != null)
          MaterialPage(
            name: '/version_setting',
            arguments: {'version': version},
            child: _wrap(context, theme, const VersionSettingPage()),
          ),
      ],
      onDidRemovePage: (_) {},
    );
  }

  Widget _wrap(BuildContext context, ThemeData theme, Widget page) {
    return PageTopBarScope(
      controller: PageTopBarController(),
      child: Material(color: theme.scaffoldBackgroundColor, child: page),
    );
  }
}
