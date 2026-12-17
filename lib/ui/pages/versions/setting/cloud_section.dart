part of 'version_setting_page.dart';

/// 云存档分项：直接内嵌 [VersionCloudSaveContent]，与启动设置保持同一卡片节奏
class _Cloud extends StatelessWidget {
  const _Cloud({
    required this.version,
    this.animate = true,
    this.enterEpoch = 0,
    this.live = true,
  });

  final Mindustry version;

  /// 卡片是否播入场动画（退场快照传 false）
  final bool animate;

  /// 换项代号：卡片错峰入场按它重播，窗口换档不重播
  final int enterEpoch;

  /// 退场快照传 false，不发起刷新与账号监听
  final bool live;

  @override
  Widget build(BuildContext context) {
    return VersionCloudSaveContent(
      version: version,
      animate: animate,
      enterEpoch: enterEpoch,
      live: live,
    );
  }
}
