import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/mindustry/settings/adapter.dart';
import 'package:copper_launcher/data/mindustry/settings/keybind_metadata.dart';
import 'package:copper_launcher/data/mindustry/settings/setting_metadata.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_checkbox.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_slider.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/components/scroll/lazy_column.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/io/print_on_debug.dart';
import 'package:flutter/material.dart';

import 'keybind_panel.dart';

/// 游戏内设置页（数据驱动）
///
/// 顶部选参考/键位版本（自动=当前选中版本）+ 跨分类搜索 / 仅看已覆盖过滤 + 分类导航；
/// 自动读取目标版本 `settings.bin` 的当前值作为参考基准，任何开关/滑条/下拉直接修改
/// 即进入覆盖态，点行尾还原图标即可恢复跟随游戏默认。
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
  static final MindustrySettings _gameDefaults = MindustrySettings.defaults();

  MindustrySettingsPatch get settings => config.setting.mindustrySettings;

  bool get settingsOverride => config.setting.mindustrySettingsOverride;

  /// 当前参考/键位版本；null = 跟随选中版本
  Mindustry? _version;

  /// 当前显示的可设置列表
  List<SettingSpec> _specs = mindustrySettingCatalog;

  /// 当前版本可编辑的键位表；null = 该版本不支持键位编辑
  List<KeybindSpec>? _keybinds;

  /// 键位面板与现值读取对应的版本
  Mindustry? _resolvedVersion;

  /// 参考版本 `settings.bin` 的真实内容（用于展示未覆盖时的当前游戏值 & 一键导入）
  MindustrySettings? _versionSettings;
  bool _hasVersionSettingsFile = false;

  SettingCategory _category = SettingCategory.common;

  /// 分类切换的舞台方向：按目标分类在左侧还是右侧决定左 / 右推入
  StageDirection _categoryDirection = StageDirection.none;

  /// 编辑版本下拉的可选列表：无适配数据的版本（低版本）自动剔除
  List<Mindustry> _editableVersions = const [];

  /// 适配数据覆盖的最小 build；null = 未知（离线等），不过滤
  int? _supportedMinBuild;

  /// 跨分类搜索词 & 仅看已覆盖开关
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _onlyOverridden = false;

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

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// 按当前版本的 build 加载适配设置并读取该版本 `settings.bin` 现值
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

    MindustrySettings? versionSettings;
    var hasFile = false;
    if (version != null) {
      final path = version.settingPath;
      hasFile = File(path).existsSync();
      if (hasFile) {
        final loaded = MindustrySettings.fromFile(path);
        if (loaded.readable) {
          versionSettings = loaded;
        }
      }
    }

    // 期间又切了编辑版本：这份结果已经过期
    if (!mounted || epoch != _loadEpoch) return;
    setState(() {
      _specs = (specs ?? mindustrySettingCatalog).where(_appliesHere).toList();
      _editableVersions = [
        for (final fold in config.versionOptions.versionFolds)
          for (final v in fold.versions)
            if (_supportedMinBuild == null ||
                v.releaseInt >= _supportedMinBuild!)
              v,
      ];
      _resolvedVersion = version;
      _versionSettings = versionSettings;
      _hasVersionSettingsFile = hasFile && versionSettings != null;
      _keybinds = version == null ? null : keybindCatalogFor(version);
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
      '已覆盖=$_overriddenCount 键位=${_keybinds?.length ?? 0} '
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
    return spec.platforms.contains(SettingPlatform.desktop);
  }

  /// 切换分类：按目标分类与当前分类的先后决定舞台推入方向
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

  bool get _isCrossCategoryFilter =>
      _searchQuery.trim().isNotEmpty || _onlyOverridden;

  int get _overriddenCount =>
      _specs.where((s) => settings.getValue(s.key) != null).length;

  /// 当前可见设置项：搜索或「仅看已覆盖」开启时跨全部分类过滤，否则按当前分类展示
  List<SettingSpec> get _visibleSpecs {
    final query = _searchQuery.trim().toLowerCase();
    final Iterable<SettingSpec> source = _isCrossCategoryFilter
        ? _specs
        : _specs.where((s) => s.categories.contains(_category));
    final filtered = source.where((spec) {
      if (_onlyOverridden && settings.getValue(spec.key) == null) return false;
      if (query.isEmpty) return true;
      return spec.title.toLowerCase().contains(query) ||
          spec.description.toLowerCase().contains(query) ||
          spec.key.toLowerCase().contains(query);
    }).toList();

    int rank(SettingSpec s) => switch (s.type) {
      SettingType.int => 0,
      SettingType.options => 1,
      SettingType.bool => 2,
    };
    return filtered..sort((a, b) => rank(a).compareTo(rank(b)));
  }

  List<SettingCategory> get _presentCategories => SettingCategory.values
      .where(
        (category) => category == SettingCategory.keybind
            ? _keybinds != null
            : _specs.any((s) => s.categories.contains(category)),
      )
      .toList();

  // ── 现值解析与写回 ──

  /// 读取目标版本 `settings.bin` 里的真实值；若文件未记录则回退到游戏默认值
  dynamic _baselineValueOf(SettingSpec spec) {
    final fromVersion = _versionSettings?[spec.key];
    if (fromVersion != null) return fromVersion;
    return _gameDefaults[spec.key];
  }

  bool _effectiveBool(SettingSpec spec) {
    final over = settings.getValue(spec.key);
    if (over is bool) return over;
    final base = _baselineValueOf(spec);
    if (base is bool) return base;
    return false;
  }

  int _effectiveInt(SettingSpec spec) {
    final min = spec.min!;
    final max = spec.max!;
    final over = settings.getValue(spec.key);
    if (over is int) return over.clamp(min, max);
    final base = _baselineValueOf(spec);
    if (base is int) return base.clamp(min, max);
    if (base is num) return base.round().clamp(min, max);
    return min;
  }

  String _effectiveOption(SettingSpec spec) {
    final over = settings.getValue(spec.key);
    if (over is String && over.isNotEmpty) return over;
    final base = _baselineValueOf(spec);
    if (base is String && base.isNotEmpty) return base;
    return 'default';
  }

  void _setValue(SettingSpec spec, dynamic value) {
    setState(() => settings.setValue(spec.key, value));
    config.save();
  }

  /// 将目标版本 `settings.bin` 里已记录的适配项一键导入到全局覆盖模板
  void _importFromResolvedVersion() {
    final source = _versionSettings;
    final version = _resolvedVersion;
    if (source == null || version == null) return;
    var imported = 0;
    setState(() {
      for (final spec in _specs) {
        if (!source.containsKey(spec.key)) continue;
        final raw = source[spec.key];
        final dynamic normalized = switch (spec.type) {
          SettingType.bool => raw is bool ? raw : null,
          SettingType.int => raw is int
              ? raw.clamp(spec.min!, spec.max!)
              : (raw is num ? raw.round().clamp(spec.min!, spec.max!) : null),
          SettingType.options =>
            raw is String && raw.isNotEmpty ? raw : null,
        };
        if (normalized != null) {
          settings.setValue(spec.key, normalized);
          imported++;
        }
      }
      if (imported > 0 && !config.setting.mindustrySettingsOverride) {
        config.setting.mindustrySettingsOverride = true;
      }
    });
    config.save();
    showToast(
      context: context,
      text: imported > 0
          ? '已从 ${version.tag} 导入 $imported 项当前设置'
          : '${version.tag} 的 settings.bin 中暂无可导入的自定义设置',
      icon: imported > 0 ? CuIcons.checkCircle : CuIcons.info,
    );
  }

  /// 一键清空所有已覆盖项（恢复跟随各版本游戏默认）
  void _clearAllOverrides() {
    final count = _overriddenCount;
    if (count == 0) return;
    setState(() {
      for (final spec in _specs) {
        if (settings.getValue(spec.key) != null) {
          settings.setValue(spec.key, null);
        }
      }
    });
    config.save();
    showToast(
      context: context,
      text: '已清空 $count 项覆盖，全部恢复跟随游戏默认',
      icon: CuIcons.refresh,
    );
  }

  // ── 数据处理 ──

  String _formatIntDisplay(int value, SettingSpec spec) {
    final shown = value * spec.displayRatio;
    final text = shown == shown.roundToDouble()
        ? shown.toStringAsFixed(0)
        : shown.toStringAsFixed(2);
    return spec.unit.isEmpty ? text : '$text${spec.unit}';
  }

  int _divisionsOf(SettingSpec spec) {
    final min = spec.min!;
    final max = spec.max!;
    if (max <= min) return 1;
    final step = (spec.step ?? 1).clamp(1, max - min);
    return ((max - min) / step).round().clamp(1, 1000);
  }

  // ── 构建 ──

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

    final contentStageId = _isCrossCategoryFilter
        ? 'filter-$_onlyOverridden-${_searchQuery.trim()}'
        : _category;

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
          _stagedBlock(2, _buildFilterAndCategoryBar(categories, categoryIndex)),
          const SizedBox(height: AppSpacing.block),
          SectionStage.section(
            stageId: contentStageId,
            direction: _isCrossCategoryFilter
                ? StageDirection.vertical
                : _categoryDirection,
            parentSlotOffset: 3,
            child: _buildCategoryContent(),
          ),
        ],
        const ShellBottomNavSpacer(),
      ],
    );
  }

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

  /// 顶部基础卡：全局覆盖开关 + 参考/键位版本 + 从当前版本导入
  Widget _buildBaseCard() {
    final l10n = AppLocalizations.of(context);
    final isKeybind = _category == SettingCategory.keybind && !_isCrossCategoryFilter;
    final overridden = _overriddenCount;
    final resolved = _resolvedVersion;

    final rows = <Widget>[
      if (!isKeybind)
        _buildRow(
          title: l10n.gameSettingOverrideTitle,
          description: '${l10n.gameSettingOverrideDesc}（所有版本共用此覆盖模板，直接修改下方任意项即自动生效）',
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
        title: isKeybind ? l10n.gameSettingTargetVersionTitle : '参考版本（目录与现值）',
        description: isKeybind
            ? l10n.gameSettingTargetVersionDesc
            : '仅用于匹配该版本支持的设置项并读取当前游戏值；普通覆盖仍全局通用',
        controlWidth: 280,
        control: CuSelect<Mindustry?>(
          options: [
            CuSelectOption<Mindustry?>(
              value: null,
              label: l10n.gameSettingFollowSelected,
            ),
            for (final version in _editableVersions)
              CuSelectOption<Mindustry?>(
                value: version,
                label: version.tag,
                hint: version.tag,
              ),
          ],
          value: _version,
          hint: l10n.gameSettingFollowSelected,
          onChanged: (value) {
            setState(() => _version = value);
            _load();
          },
        ),
      ),
      if (!isKeybind && (_hasVersionSettingsFile || overridden > 0))
        Wrap(
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.tight,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (_hasVersionSettingsFile && resolved != null)
              CuButton(
                kind: CuButtonKind.plain,
                size: CuButtonSize.compact,
                icon: CuIcons.download,
                label: '从 ${resolved.tag} 导入当前设置',
                onTap: _importFromResolvedVersion,
              ),
            if (overridden > 0)
              CuButton(
                kind: CuButtonKind.quiet,
                size: CuButtonSize.compact,
                icon: CuIcons.refresh,
                label: '清空全部覆盖 ($overridden)',
                onTap: _clearAllOverrides,
              ),
          ],
        ),
    ];

    return VersionSettingCard(
      enterKey: 'game-setting-base',
      order: 1,
      title: isKeybind
          ? l10n.gameSettingSectionVersion
          : l10n.gameSettingSectionOverride,
      subtitle: isKeybind
          ? l10n.gameSettingSectionVersionSub
          : l10n.gameSettingSectionOverrideSub,
      showDividers: rows.length > 1,
      children: rows,
    );
  }

  /// 搜索 + 仅看已覆盖 + 分类导航（宽屏分段条，窄屏下拉）
  Widget _buildFilterAndCategoryBar(
    List<SettingCategory> categories,
    int categoryIndex,
  ) {
    final colors = AppColors.of(context);
    final overridden = _overriddenCount;
    final hasQuery = _searchQuery.isNotEmpty;

    final searchField = CuTextField(
      controller: _searchController,
      hint: '搜索设置名称、说明或键名…',
      prefix: Icon(
        CuIcons.search,
        size: AppIconSize.inline,
        color: colors.itemHint,
      ),
      suffix: hasQuery
          ? CuIconButton(
              icon: CuIcons.close,
              size: AppControlHeight.compact,
              iconSize: AppIconSize.inline,
              onTap: () {
                _searchController.clear();
                setState(() => _searchQuery = '');
              },
            )
          : null,
      onChanged: (value) => setState(() => _searchQuery = value),
    );

    final overrideFilter = CuCheckbox(
      value: _onlyOverridden,
      size: CuCheckboxSize.compact,
      icon: CuIcons.tune,
      label: overridden > 0 ? '仅看已覆盖 ($overridden)' : '仅看已覆盖',
      onChanged: (value) => setState(() => _onlyOverridden = value),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 480) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.related,
                children: [
                  searchField,
                  Wrap(
                    spacing: AppSpacing.related,
                    runSpacing: AppSpacing.tight,
                    children: [overrideFilter],
                  ),
                ],
              );
            }
            return Row(
              spacing: AppSpacing.related,
              children: [
                Expanded(child: searchField),
                overrideFilter,
              ],
            );
          },
        ),
        if (!_isCrossCategoryFilter)
          _buildCategorySwitcher(categories, categoryIndex),
      ],
    );
  }

  /// 分类导航：宽屏平铺分段条，窄屏自动切为全宽下拉（带各项计数）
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
    int countOf(SettingCategory category) => category == SettingCategory.keybind
        ? (_keybinds?.length ?? 0)
        : _specs.where((s) => s.categories.contains(category)).length;
    return LayoutBuilder(
      builder: (context, constraints) {
        final needed = categories.length * itemWidth;
        if (needed <= constraints.maxWidth && constraints.maxWidth >= 520) {
          return segment;
        }
        return CuSelect<SettingCategory>(
          value: _category,
          expanded: true,
          onChanged: _selectCategory,
          options: [
            for (final category in categories)
              CuSelectOption<SettingCategory>(
                value: category,
                label: '${category.title} (${countOf(category)})',
              ),
          ],
        );
      },
    );
  }

  /// 当前分类 / 筛选结果内容卡
  Widget _buildCategoryContent() {
    final l10n = AppLocalizations.of(context);
    if (!_isCrossCategoryFilter && _category == SettingCategory.keybind) {
      final version = _resolvedVersion;
      final keybinds = _keybinds;
      return VersionSettingCard(
        enterKey: 'game-setting-keybind',
        order: 1,
        enterEpoch: _sectionEpoch,
        title: l10n.gameSettingKeybindTitle,
        subtitle: l10n.gameSettingKeybindSubtitle,
        showDividers: false,
        children: [
          if (version == null || keybinds == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
              child: Text(l10n.gameSettingKeybindUnsupported),
            )
          else
            KeybindPanel(version: version, specs: keybinds),
        ],
      );
    }

    final specs = _visibleSpecs;
    final cardTitle = _isCrossCategoryFilter
        ? (_onlyOverridden && _searchQuery.trim().isEmpty
            ? '已覆盖的设置'
            : '筛选结果')
        : _category.title;
    final cardSub = _isCrossCategoryFilter
        ? '跨全部分类匹配 ${specs.length} 项'
        : l10n.gameSettingCategoryCountSub(specs.length);

    if (specs.isEmpty) {
      return VersionSettingCard(
        enterKey: 'game-setting-empty-${_category.name}',
        order: 1,
        enterEpoch: _sectionEpoch,
        title: cardTitle,
        subtitle: cardSub,
        showDividers: false,
        children: [
          CuEmptyState(
            icon: _onlyOverridden ? CuIcons.tune : CuIcons.search,
            title: _onlyOverridden && _searchQuery.trim().isEmpty
                ? '还没有自定义覆盖项'
                : '没有匹配的设置项',
            message: _onlyOverridden && _searchQuery.trim().isEmpty
                ? '直接修改任意设置或点击「从当前版本导入」即可建立覆盖'
                : '换个关键词试试，或清除过滤条件查看全部分类',
            action: _isCrossCategoryFilter
                ? CuButton(
                    kind: CuButtonKind.plain,
                    size: CuButtonSize.compact,
                    icon: CuIcons.close,
                    label: '清除筛选',
                    onTap: () {
                      _searchController.clear();
                      setState(() {
                        _searchQuery = '';
                        _onlyOverridden = false;
                      });
                    },
                  )
                : null,
          ),
        ],
      );
    }

    final borderColor = AppColors.of(context).border;
    return VersionSettingCard(
      enterKey: 'game-setting-${_isCrossCategoryFilter ? 'filtered' : _category.name}',
      order: 1,
      enterEpoch: _sectionEpoch,
      title: cardTitle,
      subtitle: cardSub,
      showDividers: false,
      children: [
        CuLazyColumn(
          itemCount: specs.length,
          estimatedItemExtent: 76.0,
          spacing: VersionSettingCard.dividerOccupiedHeight,
          cacheKey: Object.hash(
            _isCrossCategoryFilter ? 'f' : _category,
            _searchQuery,
            _onlyOverridden,
            _sectionEpoch,
            specs.length,
          ),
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

  /// 单个设置项：直接修改即自动进入覆盖态，已覆盖项带行尾还原按钮
  List<Widget> _buildSpecGroup(SettingSpec spec) {
    return switch (spec.type) {
      SettingType.bool => [_buildBoolRow(spec)],
      SettingType.options => [_buildOptionsRow(spec)],
      SettingType.int => [_buildIntRow(spec)],
    };
  }

  String _specDescription(SettingSpec spec, {required bool overridden, required String baselineText}) {
    final tag = overridden ? '已覆盖 · 默认: $baselineText' : '跟随游戏 · 当前: $baselineText';
    if (spec.description.isEmpty) return tag;
    return '${spec.description}（$tag）';
  }

  Widget _buildResetButton(SettingSpec spec) {
    return HintLayer(
      hint: '还原为跟随游戏默认',
      child: CuIconButton(
        icon: CuIcons.refresh,
        size: AppControlHeight.compact,
        iconSize: AppIconSize.inline,
        onTap: () => _setValue(spec, null),
      ),
    );
  }

  /// 开关类设置：普通开关直接切换，变动即自动覆盖 + 行尾还原
  Widget _buildBoolRow(SettingSpec spec) {
    final overridden = settings.getValue(spec.key) != null;
    final effective = _effectiveBool(spec);
    final baseBool = _baselineValueOf(spec) == true;
    final l10n = AppLocalizations.of(context);
    final baseLabel = baseBool ? l10n.commonOn : l10n.commonOff;

    return _buildRow(
      title: spec.title,
      description: _specDescription(
        spec,
        overridden: overridden,
        baselineText: baseLabel,
      ),
      controlMinWidth: overridden ? 132 : 56,
      control: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.related,
        children: [
          if (overridden) ...[
            const CuBadge(label: '已覆盖', tone: CuBadgeTone.accent),
            _buildResetButton(spec),
          ],
          CuSwitch(
            value: effective,
            onChanged: (next) => _setValue(spec, next),
          ),
        ],
      ),
    );
  }

  /// 选项类设置：直接选值即覆盖，保留还原按钮与「跟随游戏默认」选项
  Widget _buildOptionsRow(SettingSpec spec) {
    final l10n = AppLocalizations.of(context);
    final over = settings.getValue(spec.key) as String?;
    final overridden = over != null;
    final effective = _effectiveOption(spec);
    final base = _baselineValueOf(spec);
    final baseLabel =
        (base is String && base.isNotEmpty) ? base : l10n.gameSettingGameDefault;

    final choices = <String>[
      for (final option in spec.options ?? const <String>[])
        if (option != 'default') option,
    ];
    if (effective != 'default' && !choices.contains(effective)) {
      choices.add(effective);
    }

    return _buildRow(
      title: spec.title,
      description: _specDescription(
        spec,
        overridden: overridden,
        baselineText: baseLabel,
      ),
      controlWidth: overridden ? 280 : 240,
      control: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.tight,
        children: [
          if (overridden) _buildResetButton(spec),
          Flexible(
            child: CuSelect<String>(
              expanded: true,
              options: [
                CuSelectOption<String>(
                  value: 'default',
                  label: '${l10n.gameSettingGameDefault} ($baseLabel)',
                ),
                for (final choice in choices)
                  CuSelectOption<String>(value: choice, label: choice),
              ],
              value: overridden ? over : 'default',
              hint: l10n.gameSettingGameDefault,
              onChanged: (choice) =>
                  _setValue(spec, choice == 'default' ? null : choice),
            ),
          ),
        ],
      ),
    );
  }

  /// 整数类设置：直接展示当前值滑条，拖动即自动覆盖，无需先点「覆盖」展开
  Widget _buildIntRow(SettingSpec spec) {
    final min = spec.min!;
    final max = spec.max!;
    final step = spec.step ?? 1;
    final overridden = settings.getValue(spec.key) != null;
    final display = _effectiveInt(spec);
    final baseRaw = _baselineValueOf(spec);
    final baseInt = baseRaw is num ? baseRaw.round().clamp(min, max) : min;
    final baseLabel = _formatIntDisplay(baseInt, spec);
    final span = max > min ? (max - min) : 1;
    final sliderValue = ((display - min) / span).clamp(0.0, 1.0);
    final divisions = _divisionsOf(spec);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.tight,
      children: [
        _buildRow(
          title: spec.title,
          description: _specDescription(
            spec,
            overridden: overridden,
            baselineText: baseLabel,
          ),
          controlMinWidth: overridden ? 120 : 64,
          control: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.tight,
            children: [
              CuBadge(
                label: _formatIntDisplay(display, spec),
                tone: overridden ? CuBadgeTone.accent : CuBadgeTone.neutral,
              ),
              if (overridden) _buildResetButton(spec),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.related),
          child: CuSlider(
            value: sliderValue,
            divisions: divisions,
            valueLabel: _formatIntDisplay(display, spec),
            minLabel: _formatIntDisplay(min, spec),
            maxLabel: _formatIntDisplay(max, spec),
            onChanged: (value) {
              final raw = value * (max - min) + min;
              final stepped = ((raw - min) / step).round() * step + min;
              final next = stepped.clamp(min, max);
              _setValue(spec, next);
            },
          ),
        ),
      ],
    );
  }
}
