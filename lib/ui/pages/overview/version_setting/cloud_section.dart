part of '../version_setting.dart';

/// 云存档卡：同步与槽位入口

/// 云存档分项：把原来散在宽屏侧栏 / 身份卡「更多」里的入口收成一个分项
class _Cloud extends StatelessWidget {
  const _Cloud({
    this.animate = true,
    this.enterEpoch = 0,
    required this.onOpenCloudSave,
  });

  /// 卡片是否播入场动画（退场快照传 false）
  final bool animate;

  /// 换项代号：卡片错峰入场按它重播，窗口换档不重播
  final int enterEpoch;

  /// 进云存档页
  final VoidCallback onOpenCloudSave;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VersionSettingCard(
          enterKey: 'cloud-main',
          order: 1,
          animate: animate,
          enterEpoch: enterEpoch,
          title: '云存档',
          subtitle: '把这一版的存档同步到云端；槽位、快照与配额都在云存档页里',
          children: [
            VersionSettingRow(
              title: '同步与槽位',
              description: '这一版存档的上传、历史恢复与配额都在云存档页里',
              narrow: VersionSettingRow.isNarrowLayout(context),
              control: CuButton(
                kind: CuButtonKind.plain,
                label: '打开云存档',
                icon: Icons.cloud_upload_outlined,
                onTap: onOpenCloudSave,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
