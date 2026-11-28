part of '../version_setting.dart';

/// 模组：筛选卡、已安装列表、批量浮窗、模组行、骨架、拖选与右键

class _Mods extends StatefulWidget {
  const _Mods({
    super.key,
    this.animate = true,
    this.enterEpoch = 0,
    this.onLoaded,
    this.live = true,
    this.snapshotEntries = const [],
    this.initialSelectedIds = const [],
    this.onEntries,
    this.onSelectionChanged,
  });

  /// 卡片是否播入场动画（退场快照传 false）
  final bool animate;

  /// 换段代号：卡片错峰入场按它重播
  final int enterEpoch;

  /// 读完模组后回报条数：身份卡的分段标签用
  final ValueChanged<int>? onLoaded;

  /// 是否真的去扫模组目录：退场快照传 false，只做静态展示
  final bool live;

  /// [live] 为 false 时直接展示的条目（调用方手里的最后一份）
  final List<_ModEntry> snapshotEntries;

  /// 进段时预置的选中模组内部名（探针用）
  final List<String> initialSelectedIds;

  /// 选中数量变化：页面据此显示 / 收起批量浮窗
  final ValueChanged<int>? onSelectionChanged;

  /// 读完 / 删除后把最新条目交给页面，供之后的退场快照复用
  final ValueChanged<List<_ModEntry>>? onEntries;

  @override
  State<StatefulWidget> createState() => _ModsState();
}

/// 单个已安装模组条目
class _ModEntry {
  /// 模组文件实际路径（启用态为 mods/xx.jar，禁用态为 mods/xx.jar.disable）
  String filePath;

  /// 模组元数据（从 jar/zip 内 mod.json / mod.hjson / copper.mod.json 解析，含图标）
  final Mod mod;

  /// 是否启用（settings `mod-<name>-enabled`，缺省 true）
  bool enabled;

  /// 是不是加载器的核心模组（`copper-core.jar`）：不能禁用、不能删
  final bool isCoreMod;

  _ModEntry({
    required this.filePath,
    required this.mod,
    required this.enabled,
    this.isCoreMod = false,
  });
}

/// 读取候选模组（`Isolate.run` 入口）：只吃路径，不碰 `config` / 版本对象
///
/// `Isolate.run` 的闭包里不能调实例方法（会捕获 `this`），所以这里是顶层函数；
/// 读 jar/zip 与解析元数据沿用改造前的 [FileReader]，启用状态取 settings.bin
/// 的 `mod-<internalName>-enabled`（缺省 true，`.disable` 文件名兜底）
Future<List<_ModEntry>> _scanMods(
  List<String> candidatePaths,
  String settingsPath,
) async {
  // settings.bin 里的启用状态；读不出来时按全部缺省处理（默认启用）
  var settingsStates = <String, bool>{};
  try {
    settingsStates = MindustrySettings.fromFile(settingsPath).modStates;
  } catch (e) {
    debugPrint('读取模组启用状态失败：$e');
  }

  final entries = <_ModEntry>[];
  for (final filePath in candidatePaths) {
    final fileName = p.basename(filePath);
    final disabled = fileName.endsWith('.disable');
    final baseName = disabled
        ? fileName.substring(0, fileName.length - '.disable'.length)
        : fileName;

    final reader = await FileReader.fromPath(filePath);
    final mod = reader.mod;
    if (mod == null) continue;

    entries.add(
      _ModEntry(
        filePath: filePath,
        mod: mod,
        enabled: settingsStates[mod.internalName] ?? !disabled,
        isCoreMod: baseName.startsWith('copper-core'),
      ),
    );
  }
  return entries;
}

/// 模组分类
enum _ModCategory { all, enabled, disabled }

class _ModsState extends State<_Mods> with SingleTickerProviderStateMixin {
  /// 骨架让位：读完只留 100ms（比换段快，避免真实行被骨架盖住）
  static const Duration _skeletonExitDuration = Duration(milliseconds: 100);

  /// 行入场：240ms，首行延迟 40ms、逐行再错开 32ms
  static const Duration _rowEnterDuration = Duration(milliseconds: 240);
  static const int _rowEnterBaseDelayMs = 40;
  static const int _rowEnterStepDelayMs = 32;

  List<_ModEntry> _entries = [];
  bool _loading = true;

  /// 骨架行数：列完目录就按 `min(候选数, 6)` 定下来，读完前后不跳
  int _skeletonCount = 6;

  /// 读取代数：拆树 / 重读时让上一轮结果作废
  int _readGeneration = 0;

  /// 搜索关键字
  String _searchText = '';

  /// 分类过滤
  _ModCategory _category = _ModCategory.all;

  /// Copper 独立筛选（与 [\_category] 叠加）
  bool _copperOnly = false;

  /// 选中模组的内部名集合（多选）
  final Set<String> _selectedIds = {};

  /// 搜索框 controller
  final TextEditingController _searchController = TextEditingController();

  /// 骨架退场：读完把静态骨架快照压在真实行下面淡出，播完即摘
  late final AnimationController _skeletonExit;
  late final CurvedAnimation _skeletonExitCurve;
  late final Animation<double> _skeletonOpacity;
  Widget? _skeletonSnapshot;

  @override
  void initState() {
    super.initState();
    _skeletonExit = AnimationController(
      vsync: this,
      duration: _skeletonExitDuration,
    )..addStatusListener(_onSkeletonExitStatus);
    _skeletonExitCurve = CurvedAnimation(
      parent: _skeletonExit,
      curve: Curves.easeOutCubic,
    );
    _skeletonOpacity = ReverseAnimation(_skeletonExitCurve);
    if (!widget.live) {
      // 退场快照：不重扫目录 / 不起 isolate，直接用调用方手里的最后一份条目
      _entries = List<_ModEntry>.of(widget.snapshotEntries);
      _loading = false;
      return;
    }
    _selectedIds.addAll(widget.initialSelectedIds);
    if (_selectedIds.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _notifySelection());
    }
    _loadMods();
  }

  @override
  void dispose() {
    _readGeneration++;
    _skeletonSnapshot = null;
    _skeletonExit
      ..removeStatusListener(_onSkeletonExitStatus)
      ..dispose();
    _skeletonExitCurve.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// 选中集合变化后通知页面（批量浮窗显隐）
  void _notifySelection() {
    if (!mounted) return;
    widget.onSelectionChanged?.call(_selectedIds.length);
  }

  /// 骨架播完就把快照摘掉，读取中的循环呼吸也随骨架换下而停
  void _onSkeletonExitStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (_skeletonSnapshot == null) return;
    if (!mounted) return;
    setState(() => _skeletonSnapshot = null);
  }

  /// 模组目录：走加载器时 Copper 原生模组在 `<数据目录>/copper/mods`，
  /// 原版模组仍在 `<数据目录>/mods`（加载器两个目录都扫）
  List<String> get _modsPaths => _mindustry.modsPaths;

  /// 扫描模组目录：先列候选文件（异步 I/O）定骨架行数，再把读 jar / 解压 /
  /// 解析元数据整段放到 isolate；失败退回主线程，页面不会停在骨架
  Future<void> _loadMods() async {
    VersionSettingPage.modScanCount++;
    final generation = ++_readGeneration;
    final candidates = await _listModCandidates();
    if (!mounted || generation != _readGeneration) return;

    // 骨架行数按真实候选数取 min(…, 6)：读完时前几行原地换成真实行
    setState(() => _skeletonCount = min(candidates.length, 6));

    final entries = await _scanModsOffThread(candidates);
    if (!mounted || generation != _readGeneration) return;

    setState(() {
      // 先拍静态骨架快照：真实行进来的同一帧它开始 100ms 让位
      _skeletonSnapshot = _buildStaticSkeleton();
      _entries = entries;
      _loading = false;
    });
    widget.onLoaded?.call(entries.length);
    widget.onEntries?.call(List<_ModEntry>.unmodifiable(entries));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _skeletonExit.forward(from: 0);
    });
  }

  /// 只列目录拿候选路径（纯异步 I/O，几毫秒）：`config` 与版本对象都不进来
  Future<List<String>> _listModCandidates() async {
    final paths = <String>[];
    final seenPaths = <String>{};
    for (final modsPath in _modsPaths) {
      final dir = Directory(modsPath);
      if (!await dir.exists()) continue;

      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        final disabled = name.endsWith('.disable');
        final baseName = disabled
            ? name.substring(0, name.length - '.disable'.length)
            : name;
        if (!baseName.endsWith('.jar') && !baseName.endsWith('.zip')) continue;
        if (!seenPaths.add(p.normalize(entity.path).toLowerCase())) continue;
        paths.add(entity.path);
      }
    }
    return paths;
  }

  /// 读 jar / 解压 / 解析放 UI 线程外：只传路径与 settings 路径两个纯值
  ///
  /// 实测 12 个 1.5MB 模组在主线程解析约 18~21ms（会掉一帧），isolate 约
  /// 13~19ms；失败时退回主线程同一份 `_scanMods`，结果一致
  Future<List<_ModEntry>> _scanModsOffThread(List<String> candidates) async {
    final settingsPath = _mindustry.settingPath;
    try {
      return await Isolate.run(() => _scanMods(candidates, settingsPath));
    } catch (error) {
      addLog(
        .warning,
        '模组扫描离线读取失败，改在主线程整理：${removeNewlines('$error')}',
        tag: 'Version',
      );
      return await _scanMods(candidates, settingsPath);
    }
  }

  /// 骨架快照：固定相位、不呼吸，退场那 100ms 里不驱动任何循环动画
  Widget _buildStaticSkeleton() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _skeletonCount; i++)
          _ModRowSkeleton(pulse: 0.5, showDivider: i < _skeletonCount - 1),
      ],
    );
  }

  /// 读取中的骨架：一整个呼吸列表，换下即 dispose 停掉 ticker
  Widget _buildSkeleton({required bool animate}) {
    if (animate) return _ModSkeletonList(count: _skeletonCount);
    return _buildStaticSkeleton();
  }

  /// 已安装区：读取中显示骨架；读完骨架快照在下面 100ms 淡出，真实行错峰进
  Widget _buildInstalledPanel(List<_ModEntry> visible) {
    final current = _loading
        ? _buildSkeleton(animate: true)
        : visible.isEmpty
        ? const Text('没有匹配的模组')
        : _buildModRows(visible);
    final skeleton = _skeletonSnapshot;
    if (skeleton == null) return current;

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        current,
        IgnorePointer(
          child: FadeTransition(opacity: _skeletonOpacity, child: skeleton),
        ),
      ],
    );
  }

  /// 真实行列表：按行序错峰入场（首行 40ms、逐行 +32ms），接上骨架退场；
  /// DragSelectList 保留原来的拖选
  Widget _buildModRows(List<_ModEntry> visible) {
    final visibleSelected = <int>{
      for (var i = 0; i < visible.length; i++)
        if (_selectedIds.contains(visible[i].mod.internalName)) i,
    };

    return DragSelectList(
      itemCount: visible.length,
      selected: visibleSelected,
      itemSpacing: AppSpacing.tight,
      onToggle: (index, selected) {
        final entry = visible[index];
        setState(() {
          if (selected) {
            _selectedIds.add(entry.mod.internalName);
          } else {
            _selectedIds.remove(entry.mod.internalName);
          }
        });
      },
      itemBuilder: (context, i, _) => AppearItem(
        key: ValueKey('version-setting-mod-row-${visible[i].mod.internalName}'),
        delayMs: _rowEnterBaseDelayMs + _rowEnterStepDelayMs * i,
        duration: _rowEnterDuration,
        curve: Curves.easeOutCubic,
        offset: const Offset(0, 0.12),
        animate: widget.animate,
        child: _buildModTile(visible[i]),
      ),
    );
  }

  /// 切换模组启停：写 settings + 重命名文件（禁用 → 追加 .disable；启用 → 还原）
  ///
  /// 双保险：settings 控制游戏内状态；`.disable` 后缀让游戏 load() 直接
  /// 跳过该文件（官方 load 只扫 jar/zip，不识别 .disable）
  Future<void> _toggleMod(_ModEntry entry, bool enabled) async {
    if (entry.isCoreMod) {
      addNotice(
        icon: Icons.info_outline,
        title: '核心模组',
        content: 'copper-core 由加载器维护，不能禁用',
      );
      return;
    }

    final file = File(entry.filePath);
    // 模组可能在两个目录里（copper/mods 与 mods），按它自己所在的目录改名
    final modsDirPath = p.dirname(entry.filePath);
    final baseName = p.basename(entry.filePath);

    final rawName = baseName.endsWith('.disable')
        ? baseName.substring(0, baseName.length - '.disable'.length)
        : baseName;

    // 目标文件名：启用 = 原始名；禁用 = 原始名 + .disable
    final targetName = enabled ? rawName : '$rawName.disable';
    final targetPath = p.join(modsDirPath, targetName);

    if (entry.filePath != targetPath && await file.exists()) {
      try {
        await file.rename(targetPath);
        entry.filePath = targetPath;
      } catch (e) {
        addNotice(icon: Icons.close, title: '切换失败', content: '无法重命名模组文件');
        debugPrint('重命名模组失败：$e');
        return;
      }
    }

    // 写 settings.bin 启用状态并保存
    try {
      final settings = MindustrySettings.fromFile(_mindustry.settingPath);
      settings.setModEnabled(entry.mod.internalName, enabled);
      settings.saveAsync();
    } catch (e) {
      addLog(
        .error,
        '写入模组启用状态失败 [${_mindustry.tag}]：${entry.mod.internalName}，${removeNewlines('$e')}',
        tag: 'Version',
      );
      debugPrint('写入模组启用状态失败：$e');
    }

    //启停是"重命名文件 + 写 settings"两件事，出问题时日志能看出做到哪一步
    addLog(
      .info,
      '[${_mindustry.tag}] 模组 ${entry.mod.internalName} 已${enabled ? '启用' : '禁用'}，文件：$targetPath',
      tag: 'Version',
    );
    setState(() => entry.enabled = enabled);
  }

  /// 删除模组：确认后删文件 + 移除 settings 记录
  void _deleteMod(_ModEntry entry) {
    if (entry.isCoreMod) {
      addNotice(
        icon: Icons.info_outline,
        title: '核心模组',
        content: 'copper-core 由加载器维护，不能删除',
      );
      return;
    }
    showConfirmationPopup(
      context: context,
      type: ConfirmationType.warning,
      title: '确定要删除模组 [${entry.mod.name}] ？',
      content: '将删除模组文件及其启用状态记录',
      action: () async {
        final file = File(entry.filePath);
        try {
          if (await file.exists()) await file.delete();
          try {
            final settings = MindustrySettings.fromFile(_mindustry.settingPath);
            settings.setModEnabled(entry.mod.internalName, null);
            settings.saveAsync();
          } catch (e) {
            debugPrint('移除模组启用状态失败：$e');
          }
          if (mounted) {
            setState(() {
              _entries.remove(entry);
              _selectedIds.remove(entry.mod.internalName);
            });
            widget.onLoaded?.call(_entries.length);
            widget.onEntries?.call(List<_ModEntry>.unmodifiable(_entries));
            _notifySelection();
          }
        } catch (e) {
          addNotice(icon: Icons.close, title: '删除失败', content: '无法删除模组文件');
          debugPrint('删除模组失败：$e');
        }
      },
    );
  }

  /// 全选 / 取消全选当前列表（核心模组不参与选择）
  void _toggleSelectAll() {
    final visible = _visibleEntries().where((e) => !e.isCoreMod).toList();
    if (visible.every((e) => _selectedIds.contains(e.mod.internalName))) {
      _selectedIds.removeAll(visible.map((e) => e.mod.internalName));
    } else {
      _selectedIds.addAll(visible.map((e) => e.mod.internalName));
    }
    setState(() {});
    _notifySelection();
  }

  /// 批量启停选中模组（核心模组会被 [_toggleMod] 自己挡掉）
  void _batchToggle(bool enabled) {
    final targets = _entries
        .where((e) => _selectedIds.contains(e.mod.internalName))
        .toList();
    for (final entry in targets) {
      _toggleMod(entry, enabled);
    }
    _clearSelection();
  }

  /// 批量删除选中模组（核心模组不删）
  void _batchDelete() {
    final targets = _entries
        .where((e) => _selectedIds.contains(e.mod.internalName) && !e.isCoreMod)
        .toList();
    showConfirmationPopup(
      context: context,
      type: ConfirmationType.warning,
      title: '确定要删除选中的 ${targets.length} 个模组？',
      content: '将删除这些模组文件及其启用状态记录',
      action: () async {
        for (final entry in targets) {
          final file = File(entry.filePath);
          try {
            if (await file.exists()) await file.delete();
            final settings = MindustrySettings.fromFile(_mindustry.settingPath);
            settings.setModEnabled(entry.mod.internalName, null);
            settings.saveAsync();
          } catch (e) {
            debugPrint('删除模组 $e');
          }
        }
        if (mounted) {
          setState(() {
            _entries.removeWhere(
              (e) => _selectedIds.contains(e.mod.internalName),
            );
            _selectedIds.clear();
          });
          widget.onLoaded?.call(_entries.length);
          widget.onEntries?.call(List<_ModEntry>.unmodifiable(_entries));
          _notifySelection();
        }
      },
    );
  }

  void _clearSelection() {
    setState(() => _selectedIds.clear());
    _notifySelection();
  }

  /// 搜索 + 分类过滤后的可见列表
  List<_ModEntry> _visibleEntries() {
    return _entries.where((entry) {
      final matchSearch =
          _searchText.isEmpty ||
          entry.mod.name.toLowerCase().contains(_searchText.toLowerCase()) ||
          entry.mod.author.toLowerCase().contains(_searchText.toLowerCase());
      if (!matchSearch) return false;
      // Copper 独立筛选（叠加）：按元数据类型判断（`copper.mod.json`），
      // 不靠模组名里有没有 "copper"
      if (_copperOnly && !entry.mod.copper) return false;
      switch (_category) {
        case _ModCategory.all:
          return true;
        case _ModCategory.enabled:
          return entry.enabled;
        case _ModCategory.disabled:
          return !entry.enabled;
      }
    }).toList();
  }

  /// 模组副标题：作者与版本一行，下面附上标签行（插件 / 版本不兼容 / 依赖 / 冲突）
  Widget _buildModSubtitle(_ModEntry entry) {
    final authorLine = Text(
      '作者：${removeColorTags(entry.mod.author)}     版本：${generalizeText(entry.mod.version)}',
    );
    final tags = _buildModTags(entry.mod);
    if (tags.isEmpty) return authorLine;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        authorLine,
        const SizedBox(height: 2),
        Wrap(spacing: 8, runSpacing: 2, children: tags),
      ],
    );
  }

  /// 模组标签：隐藏模组（Copper 的插件）、游戏版本不兼容、依赖、冲突；
  /// 一个都没有时返回空列表（不占位）
  List<Widget> _buildModTags(Mod mod) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final labelStyle = theme.textTheme.labelSmall;
    final tags = <Widget>[];

    if (mod.copper) {
      tags.add(
        Text('Copper', style: labelStyle?.copyWith(color: colors.interactive)),
      );
    }
    if (mod.hidden ?? false) {
      tags.add(Text('插件', style: labelStyle?.copyWith(color: colors.itemHint)));
    }
    if (!_satisfiesGameVersion(mod)) {
      tags.add(
        Text('不兼容当前游戏版本', style: labelStyle?.copyWith(color: colors.error)),
      );
    }
    if (mod.dependencies.isNotEmpty) {
      tags.add(
        Text(
          '依赖：${mod.dependencies.join('、')}',
          style: labelStyle?.copyWith(color: colors.itemHint),
        ),
      );
    }
    if (mod.conflicts.isNotEmpty) {
      tags.add(
        Text(
          '冲突：${mod.conflicts.join('、')}',
          style: labelStyle?.copyWith(color: colors.warning),
        ),
      );
    }
    return tags;
  }

  /// 模组声明的游戏版本要求（Copper 的 `dependencies.mindustry`）是否满足当前版本；
  /// 没声明要求、或版本号读不出来时都按满足处理（不判断）
  bool _satisfiesGameVersion(Mod mod) {
    final requirement = mod.gameVersionFilter;
    final gameVersion = _mindustry.gameVersionString;
    if (requirement == null || gameVersion == null) return true;
    return VersionFilter.parse(requirement).matches(gameVersion);
  }

  /// 构建单个模组 tile（含选中动画 / 禁用态样式 / 右键与滑动菜单）
  Widget _buildModTile(_ModEntry entry) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final selected = _selectedIds.contains(entry.mod.internalName);
    final icon = entry.mod.icon;
    final leading = icon != null
        ? ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: entry.enabled
                ? Image.memory(
                    icon,
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        Icon(Icons.extension_outlined, size: 48),
                  )
                // 禁用态：图标变灰
                : ColorFiltered(
                    colorFilter: const ColorFilter.matrix(<double>[
                      0.2126, 0.7152, 0.0722, 0, 0, //
                      0.2126, 0.7152, 0.0722, 0, 0, //
                      0.2126, 0.7152, 0.0722, 0, 0, //
                      0, 0, 0, 1, 0,
                    ]),
                    child: Image.memory(
                      icon,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          Icon(Icons.extension_outlined, size: 48),
                    ),
                  ),
          )
        : Icon(
            Icons.extension_outlined,
            size: 48,
            color: entry.enabled ? colors.itemPrimary : colors.itemHint,
          );

    final tile = ReboundListTile(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      borderRadius: BorderRadius.circular(6),
      elevation: selected ? 1 : 0,
      hoverElevation: 2,
      selected: selected,
      leading: leading,
      title: Text(
        entry.mod.name,
        // 禁用态：名称划删除线
        style: entry.enabled
            ? null
            : TextStyle(
                decoration: TextDecoration.lineThrough,
                color: theme.textTheme.bodyMedium?.color?.withAlpha(150),
              ),
      ),
      subtitle: _buildModSubtitle(entry),
      onTap: () {
        setState(() {
          if (_selectedIds.contains(entry.mod.internalName)) {
            _selectedIds.remove(entry.mod.internalName);
          } else {
            _selectedIds.add(entry.mod.internalName);
          }
        });
        _notifySelection();
      },
    );

    // 右键 / 长按 / 左滑菜单：禁用⇄启用 / 删除
    return ContextMenuActionField(
      enableSwipe: isMobile || kDebugMode,
      menuBuilder: (context) => [
        ContextMenuAction(
          icon: entry.enabled ? Icons.block : Icons.check,
          label: entry.enabled ? '禁用' : '启用',
          onSelected: () => _toggleMod(entry, !entry.enabled),
        ),
        ContextMenuAction(
          icon: Icons.delete_outline,
          label: '删除',
          danger: true,
          onSelected: () => _deleteMod(entry),
        ),
      ],
      actions: [
        const SizedBox(width: 2),
        SlideActionButton(
          icon: Icon(entry.enabled ? Icons.block : Icons.check),
          label: entry.enabled ? '禁用' : '启用',
          backgroundColor: Colors.transparent,
          onTap: () => _toggleMod(entry, !entry.enabled),
        ),
        const SizedBox(width: 2),
        SlideActionButton(
          icon: Icon(Icons.delete_outline),
          label: '删除',
          backgroundColor: Colors.transparent,
          onTap: () => _deleteMod(entry),
        ),
      ],
      child: tile,
    );
  }

  /// 设置行：标题 + 最多两行说明 + 右侧控件；窄布局一律上下
  Widget _buildRow({
    required String title,
    String description = '',
    required Widget control,
    double? controlWidth,
    double controlMinWidth = 110,
    bool stacked = false,
    String? controlKind,
    bool? stretchControl,
  }) {
    return VersionSettingRow(
      title: title,
      description: description,
      control: control,
      controlWidth: controlWidth,
      controlMinWidth: controlMinWidth,
      stacked: stacked ? true : null,
      narrow: VersionSettingRow.isNarrowLayout(context),
      controlKind: controlKind,
      stretchControl: stretchControl,
    );
  }

  /// 顶部筛选区：状态分段 + Copper 开关 + 搜索框
  List<Widget> _buildFilterRows() {
    return [
      _buildRow(
        title: '按状态筛选',
        controlWidth: VersionSettingRow.controlWidthWide,
        control: CuSegment(
          options: const ['全部', '已启用', '已禁用'],
          value: _category.index,
          onChanged: (index) => setState(() {
            _category = _ModCategory.values[index];
          }),
        ),
      ),
      _buildRow(
        title: '只看 Copper 模组',
        control: CuSwitch(
          value: _copperOnly,
          onChanged: (value) => setState(() => _copperOnly = value),
        ),
        controlMinWidth: 52,
      ),
      _buildRow(
        title: '搜索模组',
        controlWidth: VersionSettingRow.controlWidthWide,
        control: CuTextField(
          controller: _searchController,
          hint: '输入名称或作者',
          onChanged: (value) => setState(() => _searchText = value.trim()),
          onSubmitted: (value) => setState(() => _searchText = value.trim()),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleEntries();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VersionSettingCard(
          enterKey: 'mods-filter',
          order: 1,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '模组列表 (${_entries.length})',
          trailing: '${visible.length} 条匹配',
          subtitle: '筛选只影响列表显示，不改模组本身的启停状态',
          // 状态筛选 + Copper 开关一组，搜索一组
          dividerAfter: const {1},
          children: _buildFilterRows(),
        ),
        VersionSettingCard(
          enterKey: 'mods-installed',
          order: 2,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '已安装 (${visible.length})',
          // 列表行高与设置行不同：一行一个模组（图标 / 名称 / 元数据）
          subtitle:
              '一行一个模组，行高比设置行小；点行选中，'
              '右键或长按单个模组可以启停 / 删除，核心模组由加载器维护',
          children: [_buildInstalledPanel(visible)],
        ),
      ],
    );
  }
}

/// 模组行的图标边长与内衬：与 `_buildModTile` 的 48 图标 / 10×6 内衬一致，
/// 骨架按同一行高排版，读完前后面板不跳
const double _modIconSize = AppControlHeight.item;
const EdgeInsets _modRowPadding = EdgeInsets.symmetric(
  horizontal: 10,
  vertical: 6,
);
const double _modRowHeight = _modIconSize + AppSpacing.group;

/// 骨架行：与 `_buildModTile` 同高同内衬（48 图标 + 上下各 6），
/// 块位对齐真实行（图标 / 标题条 / 副标题条），块色随 [pulse] 呼吸
class _ModRowSkeleton extends StatelessWidget {
  const _ModRowSkeleton({required this.pulse, this.showDivider = true});

  /// 0~1 呼吸相位
  final double pulse;

  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final block = colors.highBackgroundOnCard.withValues(
      alpha: 0.45 + 0.45 * pulse,
    );

    return SizedBox(
      height: _modRowHeight,
      child: Container(
        padding: _modRowPadding,
        decoration: showDivider
            ? BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: colors.border,
                    width: AppBorderWidth.hairline,
                  ),
                ),
              )
            : null,
        child: Row(
          spacing: AppSpacing.related,
          children: [
            _bar(block, width: _modIconSize, height: _modIconSize, radius: 4),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.42,
                    child: _bar(block, height: 10),
                  ),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.26,
                    child: _bar(block, height: 8),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bar(
    Color color, {
    double? width,
    required double height,
    double radius = AppRadius.item,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// 骨架列表：一整个读取阶段的占位，1100ms 呼吸由自己的一条控制器驱动
///
/// 循环动画跟着组件走：读完时整个骨架被换下，[AnimationController.dispose]
/// 在 dispose 里把 ticker 一起收掉，不会留在读完之后的页面上空转出帧
class _ModSkeletonList extends StatefulWidget {
  const _ModSkeletonList({required this.count});

  final int count;

  @override
  State<_ModSkeletonList> createState() => _ModSkeletonListState();
}

class _ModSkeletonListState extends State<_ModSkeletonList>
    with SingleTickerProviderStateMixin {
  static const Duration _pulseDuration = Duration(milliseconds: 1100);

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: _pulseDuration,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final pulse = Curves.easeInOut.transform(_pulse.value);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < widget.count; i++)
              _ModRowSkeleton(pulse: pulse, showDivider: i < widget.count - 1),
          ],
        );
      },
    );
  }
}
