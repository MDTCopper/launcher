import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_progress.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 任务卡片重构对比样例（仅预览实验室用，供用户挑样定版）
class TaskCardVariantsPreview extends StatefulWidget {
  const TaskCardVariantsPreview({super.key});

  @override
  State<TaskCardVariantsPreview> createState() =>
      _TaskCardVariantsPreviewState();
}

enum _PreviewWidth {
  narrow('360px 窄抽屉', 360),
  standard('520px 标准抽屉', 520);

  const _PreviewWidth(this.label, this.width);
  final String label;
  final double width;
}

class _PreviewSubTask {
  const _PreviewSubTask({
    required this.title,
    required this.status,
    this.progress,
  });

  final String title;
  final TaskStatus status;
  final double? progress;
}

class _PreviewTaskSample {
  const _PreviewTaskSample({
    required this.title,
    required this.icon,
    required this.status,
    required this.timeText,
    required this.currentStep,
    required this.flowCount,
    this.progress,
    this.durationText,
    this.subTasks = const [],
    this.recentSteps = const [],
  });

  final String title;
  final IconData icon;
  final TaskStatus status;
  final double? progress;
  final String timeText;
  final String? durationText;
  final String currentStep;
  final int flowCount;
  final List<_PreviewSubTask> subTasks;
  final List<(String time, String step, TaskFlowLogLevel level)> recentSteps;
}

const _samples = <_PreviewTaskSample>[
  _PreviewTaskSample(
    title: '启动 Mindustry v160.5 · 生存主档',
    icon: Icons.rocket_launch_outlined,
    status: TaskStatus.process,
    progress: 0.64,
    timeText: '10:32:18',
    durationText: '已耗时 8s',
    currentStep: '正在拉取云端存档并校验模组依赖 (2/4)',
    flowCount: 6,
    subTasks: [
      _PreviewSubTask(
        title: '检查 Java 21 运行时',
        status: TaskStatus.completed,
        progress: 1.0,
      ),
      _PreviewSubTask(
        title: '同步云端存档 #a1b2',
        status: TaskStatus.process,
        progress: 0.64,
      ),
      _PreviewSubTask(
        title: '应用启动参数覆写',
        status: TaskStatus.pending,
      ),
      _PreviewSubTask(
        title: '拉起游戏进程',
        status: TaskStatus.pending,
      ),
    ],
    recentSteps: [
      ('10:32:18', '开始执行启动前检查', TaskFlowLogLevel.info),
      ('10:32:21', '云存档增量拉取中 (64%)', TaskFlowLogLevel.info),
    ],
  ),
  _PreviewTaskSample(
    title: '等待下载 Foo-Client 模组更新包',
    icon: Icons.hourglass_bottom_rounded,
    status: TaskStatus.pending,
    timeText: '10:33:02',
    currentStep: '排队等待前序下载槽位释放',
    flowCount: 1,
    recentSteps: [
      ('10:33:02', '任务已入队，等待调度', TaskFlowLogLevel.info),
    ],
  ),
  _PreviewTaskSample(
    title: '上传云端存档快照 · v160.5',
    icon: Icons.cloud_upload_outlined,
    status: TaskStatus.completed,
    progress: 1.0,
    timeText: '10:29:40',
    durationText: '耗时 4.2s',
    currentStep: '已上传增量包 (1.4 MB) 并更新本地基线',
    flowCount: 4,
    recentSteps: [
      ('10:29:43', '校验云端快照哈希一致', TaskFlowLogLevel.info),
      ('10:29:44', '任务完成', TaskFlowLogLevel.success),
    ],
  ),
  _PreviewTaskSample(
    title: '下载 NeoLoader 模组加载器',
    icon: Icons.extension_outlined,
    status: TaskStatus.failed,
    progress: 0.35,
    timeText: '10:25:11',
    durationText: '失败于 6s',
    currentStep: '镜像节点连接超时 (HTTP 504)，可点击重试',
    flowCount: 3,
    recentSteps: [
      ('10:25:14', '切换备用镜像源', TaskFlowLogLevel.warning),
      ('10:25:17', '请求超时：Mirror 响应 504', TaskFlowLogLevel.error),
    ],
  ),
];

class _TaskCardVariantsPreviewState extends State<TaskCardVariantsPreview> {
  int _variantIndex = 0;
  _PreviewWidth _previewWidth = _PreviewWidth.narrow;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        Wrap(
          spacing: AppSpacing.group,
          runSpacing: AppSpacing.related,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 340,
              child: CuSegment(
                key: const ValueKey('task-variants-selector'),
                options: const ['方案 A · 两段信息流', '方案 B · 侧条高密度', '方案 C · 步骤时间线'],
                value: _variantIndex,
                onChanged: (i) => setState(() => _variantIndex = i),
              ),
            ),
            SizedBox(
              width: 240,
              child: CuSegment(
                key: const ValueKey('task-variants-width'),
                options: _PreviewWidth.values.map((e) => e.label).toList(),
                value: _previewWidth.index,
                onChanged: (i) =>
                    setState(() => _previewWidth = _PreviewWidth.values[i]),
              ),
            ),
          ],
        ),
        Text(
          switch (_variantIndex) {
            0 => '方案 A（推荐）：首行仅保留「图标 + 标题 + 状态徽标」释放 360px 标题宽度，中段呈现当前步骤与子任务状态点，底栏统一收口耗时/日志条数与操作。',
            1 => '方案 B：左侧 3px 状态色条 + 10px 紧凑内衬，标题行顺带显示百分比，子步骤压缩为单行摘要，适合同时盯多个并发任务。',
            _ => '方案 C：卡片内直接嵌入最近 2 条流程日志时间线，底部一键展开全部步骤，突出「任务独立流程日志」排查体验。',
          },
          style: theme.textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: _previewWidth.width,
            padding: const EdgeInsets.all(AppSpacing.group),
            decoration: BoxDecoration(
              color: colors.pageBackground,
              borderRadius: AppRadius.panelShape,
              border: Border.all(
                color: colors.border,
                width: AppBorderWidth.hairline,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.related,
              children: [
                for (final sample in _samples)
                  switch (_variantIndex) {
                    0 => _VariantACard(sample: sample),
                    1 => _VariantBCard(sample: sample),
                    _ => _VariantCCard(sample: sample),
                  },
              ],
            ),
          ),
        ),
      ],
    );
  }
}

(String, CuBadgeTone) _badgeFor(TaskStatus status) => switch (status) {
  TaskStatus.process => ('运行中', CuBadgeTone.accent),
  TaskStatus.completed => ('已完成', CuBadgeTone.success),
  TaskStatus.failed => ('失败', CuBadgeTone.danger),
  TaskStatus.cancel => ('已取消', CuBadgeTone.neutral),
  TaskStatus.paused => ('已暂停', CuBadgeTone.warning),
  TaskStatus.pending => ('待启动', CuBadgeTone.neutral),
};

Color _toneFor(TaskStatus status, AppColors colors) => switch (status) {
  TaskStatus.process => colors.interactive,
  TaskStatus.completed => colors.success,
  TaskStatus.failed => colors.error,
  TaskStatus.paused => colors.warning,
  TaskStatus.pending || TaskStatus.cancel => colors.itemSecondary,
};

/// 方案 A：两段式信息流卡（推荐）
class _VariantACard extends StatelessWidget {
  const _VariantACard({required this.sample});
  final _PreviewTaskSample sample;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final (badgeLabel, badgeTone) = _badgeFor(sample.status);
    final tone = _toneFor(sample.status, colors);
    final finished =
        sample.status == TaskStatus.completed ||
        sample.status == TaskStatus.failed ||
        sample.status == TaskStatus.cancel;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.group),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.panelShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          Row(
            spacing: AppSpacing.related,
            children: [
              Icon(sample.icon, size: AppIconSize.item, color: tone),
              Expanded(
                child: Text(
                  sample.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colors.itemPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              CuBadge(label: badgeLabel, tone: badgeTone),
            ],
          ),
          Text(
            sample.currentStep,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: sample.status == TaskStatus.failed
                  ? colors.error
                  : colors.itemSecondary,
            ),
          ),
          if (sample.status == TaskStatus.process || sample.progress != null)
            CuProgress(
              value: (sample.progress ?? 0).clamp(0.0, 1.0),
              indeterminate:
                  sample.status == TaskStatus.process &&
                  sample.progress == null,
              label: sample.progress != null
                  ? '${(sample.progress! * 100).round()}%'
                  : null,
            ),
          if (sample.subTasks.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(AppSpacing.related),
              decoration: BoxDecoration(
                color: colors.lowBackgroundOnCard,
                borderRadius: AppRadius.itemShape,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.tight,
                children: [
                  for (final sub in sample.subTasks.take(3))
                    Row(
                      spacing: AppSpacing.tight + 2,
                      children: [
                        Icon(
                          switch (sub.status) {
                            TaskStatus.completed => Icons.check_circle_outline,
                            TaskStatus.process => Icons.timelapse_rounded,
                            TaskStatus.failed => Icons.error_outline,
                            _ => Icons.radio_button_unchecked,
                          },
                          size: 13,
                          color: _toneFor(sub.status, colors),
                        ),
                        Expanded(
                          child: Text(
                            sub.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.itemSecondary,
                            ),
                          ),
                        ),
                        if (sub.progress != null)
                          Text(
                            '${(sub.progress! * 100).round()}%',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.itemHint,
                            ),
                          ),
                      ],
                    ),
                  if (sample.subTasks.length > 3)
                    Text(
                      '还有 ${sample.subTasks.length - 3} 个后续步骤',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.itemHint,
                      ),
                    ),
                ],
              ),
            ),
          Row(
            spacing: AppSpacing.tight,
            children: [
              Expanded(
                child: Text(
                  sample.durationText != null
                      ? '${sample.timeText} · ${sample.durationText}'
                      : sample.timeText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.itemHint,
                  ),
                ),
              ),
              CuButton(
                label: '流程 (${sample.flowCount})',
                icon: Icons.article_outlined,
                kind: CuButtonKind.quiet,
                onTap: () {},
              ),
              if (sample.status == TaskStatus.process)
                CuIconButton(
                  icon: Icons.close_rounded,
                  hint: '取消任务',
                  size: 28,
                  iconSize: 16,
                  onTap: () {},
                ),
              if (sample.status == TaskStatus.failed)
                CuIconButton(
                  icon: Icons.refresh_rounded,
                  hint: '重试任务',
                  size: 28,
                  iconSize: 16,
                  onTap: () {},
                ),
              if (finished)
                CuIconButton(
                  icon: Icons.delete_outline_rounded,
                  hint: '清除任务',
                  size: 28,
                  iconSize: 16,
                  onTap: () {},
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 方案 B：左侧状态色条 + 高密度紧凑卡
class _VariantBCard extends StatelessWidget {
  const _VariantBCard({required this.sample});
  final _PreviewTaskSample sample;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final (badgeLabel, badgeTone) = _badgeFor(sample.status);
    final tone = _toneFor(sample.status, colors);

    return Container(
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 3, color: tone),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.tight + 2,
                  children: [
                    Row(
                      spacing: AppSpacing.tight + 2,
                      children: [
                        Icon(sample.icon, size: 16, color: tone),
                        Expanded(
                          child: Text(
                            sample.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colors.itemPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (sample.progress != null)
                          Text(
                            '${(sample.progress! * 100).round()}%',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: tone,
                              fontWeight: FontWeight.w600,
                            ),
                          )
                        else
                          CuBadge(label: badgeLabel, tone: badgeTone),
                      ],
                    ),
                    if (sample.status == TaskStatus.process ||
                        sample.progress != null)
                      CuProgress(
                        value: (sample.progress ?? 0).clamp(0.0, 1.0),
                        indeterminate:
                            sample.status == TaskStatus.process &&
                            sample.progress == null,
                      ),
                    Row(
                      spacing: AppSpacing.tight,
                      children: [
                        Expanded(
                          child: Text(
                            sample.subTasks.isNotEmpty
                                ? '${sample.subTasks.length} 子步 · ${sample.currentStep}'
                                : sample.currentStep,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: sample.status == TaskStatus.failed
                                  ? colors.error
                                  : colors.itemSecondary,
                            ),
                          ),
                        ),
                        CuIconButton(
                          icon: Icons.article_outlined,
                          hint: '查看流程日志 (${sample.flowCount})',
                          size: 26,
                          iconSize: 15,
                          onTap: () {},
                        ),
                        if (sample.status == TaskStatus.process)
                          CuIconButton(
                            icon: Icons.close_rounded,
                            hint: '取消任务',
                            size: 26,
                            iconSize: 15,
                            onTap: () {},
                          )
                        else if (sample.status == TaskStatus.failed)
                          CuIconButton(
                            icon: Icons.refresh_rounded,
                            hint: '重试任务',
                            size: 26,
                            iconSize: 15,
                            onTap: () {},
                          )
                        else if (sample.status == TaskStatus.completed)
                          CuIconButton(
                            icon: Icons.delete_outline_rounded,
                            hint: '清除任务',
                            size: 26,
                            iconSize: 15,
                            onTap: () {},
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 方案 C：结构化步骤时间线卡
class _VariantCCard extends StatelessWidget {
  const _VariantCCard({required this.sample});
  final _PreviewTaskSample sample;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final (badgeLabel, badgeTone) = _badgeFor(sample.status);
    final tone = _toneFor(sample.status, colors);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.group),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.panelShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          Row(
            spacing: AppSpacing.related,
            children: [
              Icon(sample.icon, size: AppIconSize.item, color: tone),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.inline,
                  children: [
                    Text(
                      sample.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.itemPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      sample.durationText ?? sample.timeText,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.itemHint,
                      ),
                    ),
                  ],
                ),
              ),
              CuBadge(label: badgeLabel, tone: badgeTone),
            ],
          ),
          if (sample.status == TaskStatus.process || sample.progress != null)
            CuProgress(
              value: (sample.progress ?? 0).clamp(0.0, 1.0),
              indeterminate:
                  sample.status == TaskStatus.process &&
                  sample.progress == null,
              label: sample.progress != null
                  ? '${(sample.progress! * 100).round()}%'
                  : null,
            ),
          if (sample.recentSteps.isNotEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.tight,
              children: [
                for (final (stepTime, stepText, level) in sample.recentSteps)
                  Row(
                    spacing: AppSpacing.tight + 2,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: switch (level) {
                            TaskFlowLogLevel.success => colors.success,
                            TaskFlowLogLevel.warning => colors.warning,
                            TaskFlowLogLevel.error => colors.error,
                            TaskFlowLogLevel.info => colors.interactive,
                          },
                        ),
                      ),
                      Text(
                        stepTime,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.itemHint,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          stepText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: level == TaskFlowLogLevel.error
                                ? colors.error
                                : colors.itemSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: AppSpacing.tight,
            children: [
              CuButton(
                label: '完整流程 (${sample.flowCount})',
                icon: Icons.timeline_rounded,
                kind: CuButtonKind.plain,
                onTap: () {},
              ),
              if (sample.status == TaskStatus.failed)
                CuButton(
                  label: '重试',
                  icon: Icons.refresh_rounded,
                  kind: CuButtonKind.quiet,
                  onTap: () {},
                ),
              if (sample.status == TaskStatus.process)
                CuIconButton(
                  icon: Icons.close_rounded,
                  hint: '取消任务',
                  size: 28,
                  iconSize: 16,
                  onTap: () {},
                ),
            ],
          ),
        ],
      ),
    );
  }
}
