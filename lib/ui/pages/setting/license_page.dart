import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/scroll/lazy_column.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/components/scroll/scroll_fade_mask.dart';

/// 开源许可子路由（从「关于」页进入）
const licensePageRouteKey = '/setting/license';

/// 自研的开源许可页
///
/// 对应 Material 的 `showLicensePage`，但用项目自己的面板 / 展开组件渲染；
/// 数据仍来自 [LicenseRegistry]（Flutter 把各依赖的 LICENSE 汇总注册进去，
/// 见构建产物 NOTICES），所以依赖增减后不用手改
///
/// 版面按「多分组设置页」模板：本项目与第三方许可各成一张卡，包条目是
/// 卡内懒加载列表，一条一行、展开看正文
///
/// 类名用 [OpenSourceLicensePage] 而非 `LicensePage`，避开 Material 同名 widget
class OpenSourceLicensePage extends StatefulWidget {
  const OpenSourceLicensePage({super.key});

  @override
  State<OpenSourceLicensePage> createState() => _OpenSourceLicensePageState();
}

class _OpenSourceLicensePageState extends State<OpenSourceLicensePage> {
  /// 包名 → 该包涉及的许可条目
  ///
  /// NOTICES 是把**同一份许可文本**的多个包并成一条，而同一个包又可能出现在多条里
  /// （一个包带多份内容不同的许可），所以直接按条目渲染会出现大量同名行；
  /// 这里按包归组，一个包一行（Material 的 LicensePage 也是这个口径）
  late final Future<Map<String, List<LicenseEntry>>> _grouped = _collect();

  static Future<Map<String, List<LicenseEntry>>> _collect() async {
    final entries = await LicenseRegistry.licenses.toList();

    final grouped = <String, List<LicenseEntry>>{};
    for (final entry in entries) {
      // 少数块没写包名：留个兜底分组，别把许可正文丢掉
      final packages = entry.packages.isEmpty
          ? [AppL10n.current.licenseUnattributed]
          : entry.packages;
      for (final package in packages) {
        grouped.putIfAbsent(package, () => []).add(entry);
      }
    }

    final sorted = grouped.entries.toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));
    return Map.fromEntries(sorted);
  }

  /// 条目正文：段落按缩进层级铺开
  static String _paragraphsText(LicenseEntry entry) => entry.paragraphs
      .map((paragraph) => '${'    ' * paragraph.indent}${paragraph.text}')
      .join('\n\n');

  /// 一个包的多份许可拼成一段（内容不同，中间空行隔开）
  static String _packagesText(List<LicenseEntry> entries) =>
      entries.map(_paragraphsText).join('\n\n');

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, List<LicenseEntry>>>(
      future: _grouped,
      builder: (context, snapshot) {
        final grouped = snapshot.data;
        if (grouped == null) {
          return Center(child: CuLoadingState(message: AppLocalizations.of(context).licenseLoading));
        }

        final narrow = AppBreakpoints.isPortraitLayout(
          MediaQuery.sizeOf(context),
        );
        final padding = narrow ? AppSpacing.group : AppSpacing.section;
        return Padding(
          padding: EdgeInsets.fromLTRB(padding, padding, padding, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 页内块级入场：两张说明卡与包列表各占一个 slot，与路由舞台共用时间轴
              _stagedBlock(1, _buildProjectCard(context)),
              _stagedBlock(2, _buildSummaryCard(context, grouped.length)),
              Expanded(
                child: _stagedBlock(3, _buildPackageCard(context, grouped)),
              ),
            ],
          ),
        );
      },
    );
  }

  /// 页内块级入场：与卡片共用同一条舞台时间轴，slot 按页面顺序排
  Widget _stagedBlock(int slot, Widget child) {
    return StageItem(
      slot: slot,
      transitionBuilder: StageTransitions.depthSlide(
        enterBegin: 0.98,
        exitEnd: 0.985,
      ),
      child: child,
    );
  }

  /// 本项目：协议与 LICENSE 原文入口
  Widget _buildProjectCard(BuildContext context) {
    return CuContentPanel(
      title: AppLocalizations.of(context).licenseThisProjectTitle,
      subtitle: AppLocalizations.of(context).licenseThisProjectSub,
      children: [
        Text(AppLocalizations.of(context).licenseThisProjectMit, style: _hintStyle(context)),
        Align(
          alignment: Alignment.centerLeft,
          child: CuButton(
            label: AppLocalizations.of(context).licenseViewFile,
            icon: CuIcons.openInNew,
            kind: CuButtonKind.plain,
            onTap: () async {
              await launchUrl(
                Uri.parse('$launcherRepoUrl/blob/main/LICENSE'),
                mode: LaunchMode.platformDefault,
              );
            },
          ),
        ),
      ],
    );
  }

  /// 第三方许可概览：包数量与展开提示
  Widget _buildSummaryCard(BuildContext context, int packageCount) {
    return CuContentPanel(
      title: AppLocalizations.of(context).licenseThirdPartyTitle,
      subtitle: AppLocalizations.of(context).licensePackageCount(packageCount),
      children: [
        CuNotice(
          tone: CuNoticeTone.note,
          text: AppLocalizations.of(context).licenseMergeNotice,
        ),
      ],
    );
  }

  /// 包列表卡：卡内是懒加载列表，包多时只构建可见条目
  Widget _buildPackageCard(
    BuildContext context,
    Map<String, List<LicenseEntry>> grouped,
  ) {
    final colors = AppColors.of(context);
    final packages = grouped.entries.toList();
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.section),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.panelShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: packages.isEmpty
          ? Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.section),
                child: CuEmptyState(
                  icon: CuIcons.inbox,
                  title: AppLocalizations.of(context).licenseEmptyTitle,
                  message: AppLocalizations.of(context).licenseEmptyMessage,
                ),
              ),
            )
          : ScrollFadeSurface(
              color: colors.cardBackground,
              child: CuSingleChildScrollView(
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CuLazyColumn(
                      itemCount: packages.length,
                      estimatedItemExtent: 64,
                      cacheKey: packages.length,
                      itemBuilder: (context, index) {
                        final item = packages[index];
                        return _LicensePackageTile(
                          name: item.key,
                          text: _packagesText(item.value),
                          count: item.value.length,
                          showDivider: index != packages.length - 1,
                        );
                      },
                    ),
                    // 末尾留竖屏底部浮岛占位：滚到底时最后一个包不会被导航岛压住
                    const ShellBottomNavSpacer(),
                  ],
                ),
              ),
            ),
    );
  }

  TextStyle? _hintStyle(BuildContext context) {
    final colors = AppColors.of(context);
    return Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: colors.itemHint);
  }
}

/// 一个包的许可条目：标题行点击展开正文
class _LicensePackageTile extends StatefulWidget {
  const _LicensePackageTile({
    required this.name,
    required this.text,
    required this.count,
    required this.showDivider,
  });

  final String name;
  final String text;
  final int count;
  final bool showDivider;

  @override
  State<_LicensePackageTile> createState() => _LicensePackageTileState();
}

class _LicensePackageTileState extends State<_LicensePackageTile> {
  bool _expanded = false;

  void _toggle() {
    setState(() => _expanded = !_expanded);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final count = widget.count;

    return DecoratedBox(
      decoration: widget.showDivider
          ? BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: colors.border,
                  width: AppBorderWidth.hairline,
                ),
              ),
            )
          : const BoxDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CuListTile(
            borderRadius: BorderRadius.zero,
            onTap: _toggle,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.group,
              vertical: AppSpacing.related,
            ),
            title: Text(
              widget.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: count > 1 ? Text(AppLocalizations.of(context).licenseEntryCount(count)) : null,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.related,
              children: [
                if (count > 1)
                  CuBadge(label: '$count', tone: CuBadgeTone.neutral),
                AnimatedRotation(
                  turns: _expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    CuIcons.chevronDown,
                    size: AppIconSize.item,
                    color: colors.itemHint,
                  ),
                ),
              ],
            ),
          ),
          CuExpand(
            expanded: _expanded,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.group,
                0,
                AppSpacing.group,
                AppSpacing.group,
              ),
              child: Text(
                widget.text,
                style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
