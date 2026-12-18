import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/mindustry/settings/adapter.dart';
import 'package:copper_launcher/data/mindustry/settings/keybind_metadata.dart';
import 'package:copper_launcher/data/mindustry/settings/setting_metadata.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_slider.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/scroll/lazy_column.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/util/io/print_on_debug.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';

import 'keybind_panel.dart';

/// 游戏内设置页（数据驱动）
///
/// 顶部选版本（自动=当前选中版本）+ 分类导航；按选中版本的 build 读
/// `setting_adapter/<min>-<max>.json` 决定显示哪些设置，分类点击切换显示，
/// 避免列表过长；值读写统一走 [MindustrySettingsPatch.getValue/setValue]
///
/// 版面按「多分组设置页」：版本与覆盖一张卡、分类切换一条分段、当前分类的设置
/// 再一张卡；分类切换走页内分项舞台（左右柔和推入）
class GameSettingPage extends StatefulWidget {
  const GameSettingPage({super.key});

  /// 测试探针：页面创建次数与设置适配数据加载次数（窗口换档不应增长）
  @visibleForTesting
  static int debugInitCount = 0;

  @visibleForTesting
  static int debugAdapterLoadCount = 0;

  @visibleForTesting
  static void resetTestingHooks() {
    debugInitCount = 0;
    debugAdapterLoadCount = 0;
  }

  @override
  State<StatefulWidget> createState() => _GameSettingPageState();
}

class _GameSettingPageState extends State<GameSettingPage> {
  MindustrySettingsPatch get settings => config.setting.mindustrySettings;

  bool get settingsOverride => config.setting.mindustrySettingsOverride;

  /// 当前编辑的版本；null = 跟随选中版本
  Mindustry? _version;

  /// 当前显示的可设置列表
  List<SettingSpec> _specs = mindustrySettingCatalog;

  /// 当前版本可编辑的键位表；null = 该版本不支持键位编辑
  List<KeybindSpec>? _keybinds;

  /// 键位面板要读写的版本（与设置项同一个编辑版本）
  Mindustry? _resolvedVersion;

  SettingCategory _category = SettingCategory.common;

  /// 分类切换的舞台方向：按目标分类在左侧还是右侧决定左 / 右推入
  StageDirection _categoryDirection = StageDirection.none;

  /// 编辑版本下拉的可选列表：无适配数据的版本（低版本）自动剔除
  List<Mindustry> _editableVersions = const [];

  /// 适配数据覆盖的最小 build；null = 未知（离线等），不过滤
  int? _supportedMinBuild;

  /// 整数滑块在「未覆盖」时展示的缓存值
  final Map<String, int> _intCache = {};

  /// 载入代号：连续切编辑版本时，迟到的旧回包直接丢弃，避免串显上一个版本的结果
  int _loadEpoch = 0;

  /// 分类切换代号：自增即重播分类内容卡入场；窗口换档不增，卡片不重播
  int _sectionEpoch = 0;

  @override
  void initState() {
    super.initState();
    GameSettingPage.debugInitCount++;
    _load();
  }

  /// 按当前版本的 build 加载适配设置；无适配文件则用完整目录
  Future<void> _load() async {
    GameSettingPage.debugAdapterLoadCount++;
    final epoch = ++_loadEpoch;
    final version = _version ?? config.versionOptions.selectedVersion;
    final build = version?.releaseInt;
    List<SettingSpec>? specs;
    if (build != null) {
      specs = await SettingAdapter.loadForBuild(build);
    }
    _supportedMinBuild = await SettingAdapter.minSupportedBuild();

    // 期间又切了编辑版本：这份结果已经过期
    if (!mounted || epoch != _loadEpoch) return;
    setState(() {
      //只保留适用于当前平台（或全平台）的设置项
      _specs = (specs ?? mindustrySettingCatalog).where(_appliesHere).toList();
      //版本下拉自动移除不适用的版本（低于适配覆盖范围，settings 覆写无效）
      _editableVersions = [
        for (final fold in config.versionOptions.versionFolds)
          for (final v in fold.versions)
            if (_supportedMinBuild == null ||
                v.releaseInt >= _supportedMinBuild!)
              v,
      ];
      //键位表跟着编辑版本走；不支持的版本（v6 及更早）没有这一栏
      _resolvedVersion = version;
      _keybinds = version == null ? null : keybindCatalogFor(version);
      //切到第一个仍有设置的分类
      final present = <SettingCategory>{
        ..._specs.expand((s) => s.categories),
        if (_keybinds != null) SettingCategory.keybind,
      };
      if (!present.contains(_category)) {
        _category = present.isEmpty ? SettingCategory.common : present.first;
      }
    });
    printOnDebug(
      '[GameSettingPage] build=$build 适配项=${_specs.length} '
      '常用=${_specs.where((s) => s.categories.contains(SettingCategory.common)).length} '
      '键位=${_keybinds?.length ?? 0} '
      '来源=${specs != null ? "适配文件" : "内置目录兜底"}',
    );
  }

  /// 该设置项是否适用于当前平台（[SettingSpec.platforms] 为空 = 全平台）
  static bool _appliesHere(SettingSpec spec) {
    if (spec.platforms.isEmpty) return true;
    if (Platform.isAndroid) {
      return spec.platforms.contains(SettingPlatform.android);
    }
    if (Platform.isMacOS) {
      return spec.platforms.contains(SettingPlatform.desktop) ||
          spec.platforms.contains(SettingPlatform.macos);
    }
    // Windows / Linux
    return spec.platforms.contains(SettingPlatform.desktop);
  }

  /// 切换分类：按目标分类与当前分类的先后决定舞台推入方向，
  /// 让内容顺着切换方向平移（往右切内容从右进、往左切从左进）
  void _selectCategory(SettingCategory category) {
    if (category == _category) return;
    final categories = _presentCategories;
    final from = categories.indexOf(_category);
    final to = categories.indexOf(category);
    setState(() {
      _categoryDirection = StageDirection.horizontal(forward: to >= from);
      _category = category;
      _sectionEpoch++;
    });
  }

  /// 当前分类的条目：调整条（滑块）在前、下拉次之、开关在后，
  /// 同类型内保持数据原顺序
  List<SettingSpec> get _categorySpecs {
    final specs = _specs
        .where((s) => s.categories.contains(_category))
        .toList();
    int rank(SettingSpec s) => switch (s.type) {
      SettingType.int => 0,
      SettingType.options => 1,
      SettingType.bool => 2,
    };
    return specs..sort((a, b) => rank(a).compareTo(rank(b)));
  }

  List<SettingCategory> get _presentCategories => SettingCategory.values
      .where(
        (category) => category == SettingCategory.keybind
            ? _keybinds != null
            : _specs.any((s) => s.categories.contains(category)),
      )
      .toList();

  // ── 写回 ──

  void _setValue(SettingSpec spec, dynamic value) {
    setState(() => settings.setValue(spec.key, value));
    config.save();
  }

  // ── 数据处理 ──

  String _formatIntDisplay(int value, SettingSpec spec) {
    final shown = value * spec.displayRatio;
    final text = shown == shown.roundToDouble()
        ? shown.toStringAsFixed(0)
        : shown.toStringAsFixed(2);
    return spec.unit.isEmpty ? text : '$text${spec.unit}';
  }

  /// 整数滑块的档位数：按 [SettingSpec.step] 换算
  int _divisionsOf(SettingSpec spec) {
    final min = spec.min!;
    final max = spec.max!;
    if (max <= min) return 1;
    final step = (spec.step ?? 1).clamp(1, max - min);
    return ((max - min) / step).round().clamp(1, 1000);
  }

  // ── 构建 ──

  /// 设置行：标题 + 最多两行说明 + 右侧控件；窄布局按控件类型自动转上下
  Widget _buildRow({
    required String title,
    String description = '',
    required Widget control,
    double? controlWidth,
    double controlMinWidth = 110,
    bool? stacked,
    String? controlKind,
    bool? stretchControl,
    bool fullWidthDescription = false,
  }) {
    return VersionSettingRow(
      title: title,
      description: description,
      control: control,
      controlWidth: controlWidth,
      controlMinWidth: controlMinWidth,
      stacked: stacked,
      narrow: VersionSettingRow.isNarrowLayout(context),
      controlKind: controlKind,
      stretchControl: stretchControl,
      fullWidthDescription: fullWidthDescription,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNarrow = VersionSettingRow.isNarrowLayout(context);
    final pagePadding = isNarrow ? AppSpacing.group : AppSpacing.section;
    final categories = _presentCategories;
    final categoryIndex = categories.isEmpty
        ? 0
        : categories.indexOf(_category).clamp(0, categories.length - 1);

    return CuListView(
      key: const PageStorageKey<String>('game-setting-scroll'),
      showScrollbar: true,
      padding: EdgeInsets.fromLTRB(
        pagePadding,
        pagePadding,
        pagePadding,
        AppSpacing.section,
      ),
      children: [
        _buildBaseCard(),
        if (categories.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.section),
          _stagedBlock(2, _buildCategorySwitcher(categories, categoryIndex)),
          const SizedBox(height: AppSpacing.block),
          SectionStage.section(
            stageId: _category,
            direction: _categoryDirection,
            parentSlotOffset: 3,
            child: _buildCategoryContent(),
          ),
        ],
        // 竖屏底部浮岛占位：滚到底时最后一张卡不会被导航岛压住
        const ShellBottomNavSpacer(),
      ],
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

  /// 覆盖开关 + 编辑版本：两张信息合成一张卡
  Widget _buildBaseCard() {
    final isKeybind = _category == SettingCategory.keybind;
    final rows = <Widget>[
      if (!isKeybind)
        _buildRow(
          title: AppLocalizations.of(context).gameSettingOverrideTitle,
          description: AppLocalizations.of(context).gameSettingOverrideDesc,
          controlMinWidth: 52,
          control: CuSwitch(
            value: settingsOverride,
            onChanged: (value) {
              setState(() {
                config.setting.mindustrySettingsOverride = value;
                config.save();
              });
            },
          ),
        ),
      _buildRow(
        title: AppLocalizations.of(context).gameSettingTargetVersionTitle,
        description: AppLocalizations.of(context).gameSettingTargetVersionDesc,
        controlWidth: 280,
        control: CuSelect<Mindustry?>(
          options: [
            CuSelectOption<Mindustry?>(value: null, label: AppLocalizations.of(context).gameSettingFollowSelected),
            for (final version in _editableVersions)
              CuSelectOption<Mindustry?>(
                value: version,
                label: version.tag,
                hint: version.tag,
              ),
          ],
          value: _version,
          hint: AppLocalizations.of(context).gameSettingFollowSelected,
          onChanged: (value) {
            setState(() => _version = value);
            _load();
          },
        ),
      ),
    ];
    return VersionSettingCard(
      enterKey: 'game-setting-base',
      order: 1,
      title: isKeybind ? AppLocalizations.of(context).gameSettingSectionVersion : AppLocalizations.of(context).gameSettingSectionOverride,
      subtitle: isKeybind ? AppLocalizations.of(context).gameSettingSectionVersionSub : AppLocalizations.of(context).gameSettingSectionOverrideSub,
      dividerAfter: rows.length > 1 ? const {0} : const {},
      children: rows,
    );
  }

  /// 分类切换：内容区内嵌分段，条目多到放不下时横向滚动（不拉通栏分割线）
  Widget _buildCategorySwitcher(
    List<SettingCategory> categories,
    int categoryIndex,
  ) {
    const itemWidth = 80.0;
    final segment = CuSegment(
      options: [for (final category in categories) category.title],
      value: categoryIndex,
      onChanged: (position) => _selectCategory(categories[position]),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final needed = categories.length * itemWidth;
        if (needed <= constraints.maxWidth) return segment;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: needed, child: segment),
        );
      },
    );
  }

  /// 当前分类内容：键位分类渲染键位面板，其余分类按设置项搭卡片
  Widget _buildCategoryContent() {
    if (_category == SettingCategory.keybind) {
      final version = _resolvedVersion;
      final keybinds = _keybinds;
      return VersionSettingCard(
        enterKey: 'game-setting-keybind',
        order: 1,
        enterEpoch: _sectionEpoch,
        title: AppLocalizations.of(context).gameSettingKeybindTitle,
        subtitle: AppLocalizations.of(context).gameSettingKeybindSubtitle,
        showDividers: false,
        children: [
          if (version == null || keybinds == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
              child: Text(AppLocalizations.of(context).gameSettingKeybindUnsupported),
            )
          else
            KeybindPanel(version: version, specs: keybinds),
        ],
      );
    }

    final specs = _categorySpecs;
    if (specs.isEmpty) {
      return VersionSettingCard(
        enterKey: 'game-setting-${_category.name}',
        order: 1,
        enterEpoch: _sectionEpoch,
        title: _category.title,
        subtitle: AppLocalizations.of(context).gameSettingCategoryEmptySub,
        showDividers: false,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
            child: Text(AppLocalizations.of(context).gameSettingCategoryEmptyBody),
          ),
        ],
      );
    }

    // 每个设置项自成一组：整数项的行 + 滑条强相关，组内不放分割线；
    // 通过 CuLazyColumn 按视口懒加载，避免分类条目较多时切换卡顿
    final borderColor = AppColors.of(context).border;
    return VersionSettingCard(
      enterKey: 'game-setting-${_category.name}',
      order: 1,
      enterEpoch: _sectionEpoch,
      title: _category.title,
      subtitle: AppLocalizations.of(context).gameSettingCategoryCountSub(specs.length),
      showDividers: false,
      children: [
        CuLazyColumn(
          itemCount: specs.length,
          estimatedItemExtent: 76.0,
          spacing: VersionSettingCard.dividerOccupiedHeight,
          cacheKey: Object.hash(_category, _sectionEpoch, specs.length),
          itemKeyBuilder: (index) =>
              ValueKey('game-setting-spec-${specs[index].key}'),
          dividerBuilder: (_, index) => Padding(
            key: ValueKey('game-setting-divider-${_category.name}-$index'),
            padding: const EdgeInsets.symmetric(
              vertical: VersionSettingCard.dividerPadding,
            ),
            child: SizedBox(
              height: AppBorderWidth.hairline,
              width: double.infinity,
              child: ColoredBox(color: borderColor),
            ),
          ),
          itemBuilder: (_, index) {
            final group = _buildSpecGroup(specs[index]);
            if (group.length == 1) return group.first;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: group,
            );
          },
        ),
      ],
    );
  }

  /// 单个设置项的控件组：整数项是「覆盖分段 + 展开的滑条」
  List<Widget> _buildSpecGroup(SettingSpec spec) {
    return switch (spec.type) {
      SettingType.bool => [_buildBoolRow(spec)],
      SettingType.options => [_buildOptionsRow(spec)],
      SettingType.int => [_buildIntRow(spec), _buildIntSlider(spec)],
    };
  }

  /// 开关类设置：游戏默认 / 开 / 关 三态互斥
  Widget _buildBoolRow(SettingSpec spec) {
    final value = settings.getValue(spec.key) as bool?;
    final selected = value == null ? 0 : (value ? 1 : 2);
    return _buildRow(
      title: spec.title,
      description: spec.description,
      controlWidth: 240,
      control: CuSegment(
        options: [AppLocalizations.of(context).commonDefault, AppLocalizations.of(context).commonOn, AppLocalizations.of(context).commonOff],
        value: selected,
        onChanged: (index) {
          _setValue(spec, switch (index) {
            0 => null,
            1 => true,
            _ => false,
          });
        },
      ),
    );
  }

  /// 选项类设置：下拉里「游戏默认」对应不覆盖，其余对应写回值
  Widget _buildOptionsRow(SettingSpec spec) {
    final value = settings.getValue(spec.key) as String?;
    final choices = <String>[
      for (final option in spec.options ?? const <String>[])
        if (option != 'default') option,
    ];
    // 存档里的值可能不在候选表里（换过版本 / 手改过文件）：补一项显示当前值
    if (value != null && value != 'default' && !choices.contains(value)) {
      choices.add(value);
    }
    return _buildRow(
      title: spec.title,
      description: spec.description,
      controlWidth: 260,
      control: CuSelect<String>(
        options: [
          CuSelectOption<String>(value: 'default', label: AppLocalizations.of(context).gameSettingGameDefault),
          for (final choice in choices)
            CuSelectOption<String>(value: choice, label: choice),
        ],
        value: value ?? 'default',
        hint: AppLocalizations.of(context).gameSettingGameDefault,
        onChanged: (choice) =>
            _setValue(spec, choice == 'default' ? null : choice),
      ),
    );
  }

  /// 整数类设置：先选是否覆盖，覆盖时才展开滑条
  Widget _buildIntRow(SettingSpec spec) {
    final override = settings.getValue(spec.key) != null;
    return _buildRow(
      title: spec.title,
      description: spec.description,
      controlWidth: 220,
      control: CuSegment(
        options: [AppLocalizations.of(context).gameSettingKeepGame, AppLocalizations.of(context).gameSettingDoOverride],
        value: override ? 1 : 0,
        onChanged: (index) {
          setState(() {
            settings.setValue(
              spec.key,
              index == 0 ? null : (_intCache[spec.key] ?? spec.min!),
            );
          });
          config.save();
        },
      ),
    );
  }

  /// 整数滑条：强相关联动组，收起后完全不占位
  Widget _buildIntSlider(SettingSpec spec) {
    final min = spec.min!;
    final max = spec.max!;
    final step = spec.step ?? 1;

    final field = settings.getValue(spec.key) as int?;
    if (field != null) _intCache[spec.key] = field;
    final display = field ?? _intCache[spec.key] ?? min;
    final span = max > min ? (max - min) : 1;
    final sliderValue = ((display - min) / span).clamp(0.0, 1.0);
    final divisions = _divisionsOf(spec);

    return CuExpand(
      expanded: field != null,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.related),
        child: CuSlider(
          value: sliderValue,
          divisions: divisions,
          valueLabel: _formatIntDisplay(display, spec),
          minLabel: _formatIntDisplay(min, spec),
          maxLabel: _formatIntDisplay(max, spec),
          onChanged: (value) {
            setState(() {
              final raw = value * (max - min) + min;
              final stepped = ((raw - min) / step).round() * step + min;
              final next = stepped.clamp(min, max);
              _intCache[spec.key] = next;
              settings.setValue(spec.key, next);
            });
            config.save();
          },
        ),
      ),
    );
  }
}
