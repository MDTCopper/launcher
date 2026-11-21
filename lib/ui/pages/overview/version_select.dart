import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/local_game_importer.dart';
import 'package:copper_launcher/domain/steam_library.dart';
import 'package:copper_launcher/domain/steam_version.dart';
import 'package:copper_launcher/domain/version_variant.dart';
import 'package:copper_launcher/ui/components/animation/appear_item.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_menu.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_tab_bar.dart';
import 'package:copper_launcher/ui/components/input/tag_input_dialog.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/version/version_row.dart';
import 'package:copper_launcher/ui/dialog/custom_animated_dialog.dart';
import 'package:copper_launcher/ui/page_framwork/list_view_page.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:copper_launcher/util/format/path_format.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/os.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:copper_launcher/util/validate/windows_file_name_validator.dart';
import 'package:file_selector/file_selector.dart' show XTypeGroup;
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import 'package:flutter/material.dart';

////version_select
const versionSelectPageRouteKey = '/version_select';

/// 一条版本的纯值快照：路径已在主线程解析成可读形态，isolate 只处理字符串
class _VersionSeed {
  const _VersionSeed({
    required this.id,
    required this.jarPath,
    required this.addMillis,
  });

  final String id;
  final String jarPath;
  final int addMillis;
}

/// 读完的行：id 用于回主线程关联版本记录，路径标签直接给行显示
class _VersionEntry {
  const _VersionEntry({required this.id, required this.jarLabel});

  final String id;
  final String jarLabel;
}

/// 读取一个目录的离线部分：按添加时间倒序 + 每行 jar 路径标签
///
/// 入参只有纯值，`config` / `Mindustry` 都不进 isolate；`AppPaths` 的静态路径表
/// 在子 isolate 里是空的，所以路径解析留在主线程的快照里做
List<_VersionEntry> _readEntries(List<_VersionSeed> seeds) {
  final ordered = List<_VersionSeed>.of(seeds)
    ..sort((a, b) => b.addMillis.compareTo(a.addMillis));
  return [
    for (final seed in ordered)
      _VersionEntry(id: seed.id, jarLabel: versionJarLabel(seed.jarPath)),
  ];
}

/// 主线程拍纯值快照：版本记录 → 原始值，路径在这里解析
List<_VersionSeed> _snapshotVersions(Iterable<Mindustry> versions) {
  return [
    for (final version in versions)
      _VersionSeed(
        id: version.id,
        jarPath: version.resolvedJarPath,
        addMillis: version.addTime.millisecondsSinceEpoch,
      ),
  ];
}

class VersionSelectPage extends StatefulWidget {
  const VersionSelectPage({super.key});
  @override
  State<StatefulWidget> createState() => _VersionSelectPageState();
}

//选择版本页面
class _VersionSelectPageState extends State<VersionSelectPage>
    with SingleTickerProviderStateMixin {
  /// 版本行入场：240ms，首行延迟 40ms、逐行再错开 32ms
  static const Duration _rowEnterDuration = Duration(milliseconds: 240);
  static const int _rowEnterBaseDelayMs = 40;
  static const int _rowEnterStepDelayMs = 32;

  /// 旧内容退场：切目录 / 切分类 / 切收藏 260ms；骨架让位要快，100ms
  static const Duration _contentExitDuration = Duration(milliseconds: 260);
  static const Duration _skeletonExitDuration = Duration(milliseconds: 100);

  /// 读取的最短停留：离线整理只有几毫秒，骨架 / 旧内容至少留一帧以上的时间再换，
  /// 否则读完就切会看起来闪一下
  static const Duration _minimumReadDuration = Duration(milliseconds: 160);

  final List<VersionFold> _versionFolds = config.versionOptions.versionFolds;

  static int _index = 0;

  /// 分类：0 全部 / 1 原版 / 2 Copper / 3 测试
  int _category = 0;

  /// 只看收藏
  bool _likeOnly = false;

  /// 当前目录读到的行；null 表示还在读，列表里是骨架
  List<_VersionEntry>? _read;

  /// 正在读取、但还没换上来的目标目录：这段时间显示的仍是旧目录的列表
  int? _pendingFoldIndex;

  /// 读取代数：切目录时让上一次读的结果作废
  int _readGeneration = 0;

  /// 一次性读取的定时器：读完即弃，页面销毁时取消
  Timer? _readTimer;

  /// 当前内容的代号：换内容时 +1，让整块内容重新入场
  int _contentEpoch = 0;

  /// 旧内容的退场层：换内容前把旧内容拍一张静态快照，播完即清空
  late final AnimationController _exitFade;
  late final Animation<double> _exitOpacity;
  Widget? _exitingContent;

  /// 当前目录是页内分项：作为顶栏在「版本选择」段之后追加的方框
  void _reportFold() {
    if (!mounted) return;
    final folds = _versionFolds;
    if (folds.isEmpty) {
      PageTopBar.of(context).setSections(const []);
      return;
    }
    final index = _index.clamp(0, folds.length - 1);
    PageTopBar.of(context).setSections([folds[index].tag]);
  }

  @override
  void initState() {
    super.initState();
    if (_versionFolds.isNotEmpty && _index >= _versionFolds.length) {
      _index = _versionFolds.length - 1;
    }
    _exitFade = AnimationController(
      vsync: this,
      duration: _contentExitDuration,
    )..addStatusListener(_onExitStatus);
    _exitOpacity = ReverseAnimation(_exitFade);
    _readFold(_index);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reportFold();
  }

  @override
  void dispose() {
    _readTimer?.cancel();
    _readTimer = null;
    _exitingContent = null;
    _exitFade
      ..removeStatusListener(_onExitStatus)
      ..dispose();
    super.dispose();
  }

  /// 退场播完就把快照摘掉，旧内容不再留在树上
  void _onExitStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _exitingContent == null) return;
    if (!mounted) return;
    setState(() => _exitingContent = null);
  }

  /// 换内容前把当前内容拍成静态快照：退场层淡出它，新内容自己按行错峰入场
  ///
  /// 快照不带入场动画、骨架也不呼吸，所以退场期间没有别的动画在跑；
  /// 两套时钟各用各的，不互相乘算
  void _beginExit({Duration? duration}) {
    final isPortrait = AppBreakpoints.isPortraitLayout(
      MediaQuery.sizeOf(context),
    );
    _exitingContent = _buildContent(isPortrait: isPortrait, animate: false);
    _contentEpoch++;
    _exitFade.duration = duration ?? _contentExitDuration;
    // 不在 build 期间启动控制器：等这一帧画完再播
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _exitFade.forward(from: 0);
    });
  }

  /// 读取一个目录：主线程拍纯值快照，排序与路径标签在 isolate 里算，回来再换内容
  Future<void> _readFold(int foldIndex) async {
    final generation = ++_readGeneration;
    _readTimer?.cancel();
    _readTimer = null;
    final seeds = _snapshotVersions(_versionFolds[foldIndex].versions);
    final stopwatch = Stopwatch()..start();
    final entries = await _readEntriesOffThread(seeds);
    if (!mounted || generation != _readGeneration) return;

    final remaining = _minimumReadDuration - stopwatch.elapsed;
    if (remaining > Duration.zero) {
      _readTimer = Timer(remaining, () {
        _readTimer = null;
        if (!mounted || generation != _readGeneration) return;
        _applyRead(foldIndex, entries);
      });
      return;
    }
    _applyRead(foldIndex, entries);
  }

  /// 离屏整理：isolate 只拿纯值，失败时退回主线程算一遍，不让页面停在骨架
  Future<List<_VersionEntry>> _readEntriesOffThread(
    List<_VersionSeed> seeds,
  ) async {
    try {
      return await Isolate.run(() => _readEntries(seeds));
    } catch (error) {
      addLog(
        .warning,
        '版本列表离线读取失败，改在主线程整理：${removeNewlines('$error')}',
        tag: 'Version',
      );
      return _readEntries(seeds);
    }
  }

  /// 读完换内容：旧内容（骨架或上一个目录的行）原地淡出，新内容按行错峰入场
  void _applyRead(int foldIndex, List<_VersionEntry> entries) {
    if (!mounted) return;
    final wasSkeleton = _read == null;
    setState(() {
      _beginExit(
        duration: wasSkeleton ? _skeletonExitDuration : _contentExitDuration,
      );
      _index = foldIndex.clamp(0, _versionFolds.length - 1);
      _pendingFoldIndex = null;
      _read = entries;
    });
    _reportFold();
  }

  /// 目录整体换掉（新建 / 删除当前目录 / 扫描后跳目录）：内容作废，回到骨架等新目录
  ///
  /// 必须在改 [_index] 之前调用，快照拍的才是旧目录的内容
  void _resetRead() {
    _beginExit(duration: _skeletonExitDuration);
    _read = null;
    _pendingFoldIndex = null;
  }

  /// 换目录：旧列表留在原处，读完再一次性换（避免闪一屏骨架）
  void _switchFold(int index) {
    if (index < 0 || index >= _versionFolds.length) return;
    if (index == _index || index == _pendingFoldIndex) return;
    setState(() => _pendingFoldIndex = index);
    _readFold(index);
  }

  void _delete(Mindustry version) {
    final index = _versionFolds[_index].versions.indexWhere(
      (v) => v == version,
    );
    if (index == -1) {
      debugPrint('没有找到配置信息');
      return;
    }
    final tag = version.tag;
    showConfirmationPopup(
      context: context,
      type: ConfirmationType.warning,
      title: '确定删除 [$tag]？',
      content: '[$tag] 的游戏文件与它的存档 / mod / 整合包 / 蓝图 / 地图都会被删除',
      action: () async {
        // 统一删除逻辑（含共享 jar 检查：同一 jarPath 被其它版本引用时不删本体）
        final deleted = await config.versionOptions.deleteVersion(version);
        if (!deleted) {
          debugPrint('删除失败：无法删除游戏文件 $tag');
          return;
        }
        // 页面先退也要把删除结果落盘，所以只守重建这一步
        if (mounted) setState(() {});
        await config.save();
        _updateView();
      },
    );
  }

  /// 重命名目录（fold 项）的 tag，路径不变
  void _renameFold(int index) async {
    if (index < 0 || index >= _versionFolds.length) return;
    final fold = _versionFolds[index];
    final tag = await showAnimatedDialog<String>(
      context: context,
      pageBuilder: (_, _, _) => TagInputDialog(
        title: '重命名目录',
        label: '目录名称',
        defaultText: fold.tag,
        validate: (tag) {
          final e = WindowsFileNameValidator.tagValidate(tag);
          if (e != null) return e;
          if (_versionFolds.any((other) => other != fold && other.tag == tag)) {
            return '名称已存在';
          }
          return null;
        },
      ),
    );
    if (tag == null || tag == fold.tag || !mounted) return;
    setState(() => fold.tag = tag);
    await config.save();
    _updateView();
  }

  /// 删除游戏目录（fold 项），移除其中的版本记录
  void _deleteFold(int index) {
    if (index < 0 || index >= _versionFolds.length) return;
    final fold = _versionFolds[index];
    showConfirmationPopup(
      context: context,
      type: ConfirmationType.warning,
      title: '确定要删除目录 [${fold.tag}] ？',
      content: '将移除该目录下的所有版本记录',
      action: () async {
        setState(() {
          // 删的是当前目录：读到的内容不再对应当前目录，回到骨架
          if (index == _index) _resetRead();
          _versionFolds.removeAt(index);
          // 修正当前选中 fold 下标，避免越界
          if (_index >= _versionFolds.length) {
            _index = _versionFolds.isEmpty ? 0 : _versionFolds.length - 1;
          }
        });
        await config.save();
        _updateView();
      },
    );
  }

  void _select(Mindustry version) async {
    config.versionOptions.selectedVersion = version;
    addLog(.info, '切换版本 [${version.tag}]：${version.release}', tag: 'Version');
    Navigator.pop(context);
    await config.save();
  }

  //收藏
  void _collect(Mindustry version) async {
    final index = _versionFolds[_index].versions.indexWhere(
      (v) => v == version,
    );
    if (index == -1) return;
    _versionFolds[_index].versions[index].like =
        !_versionFolds[_index].versions[index].like;
    await config.save();
    // 收藏只影响行内星标与计数，读到的行不变，不必重读
    if (mounted) setState(() {});
  }

  /// 数据变更后的刷新：调用点已通过 setState 更新数据，这里兜底重建并重读当前目录
  ///
  /// 不用 pushReplacementNamed 整页替换——整页替换会打断上级页面（launch）
  /// 的 await 路由语义（await 绑定旧 route，替换后提前完成导致列表刷新失联），
  /// 且使局部状态（滚动 / 折叠）重置；本页数据源是 config 引用，setState 足够
  void _updateView() {
    if (!mounted) return;
    setState(() {});
    _reportFold();
    _readFold(_index);
  }

  void _popToSettingOf(Mindustry version) {
    final index = _versionFolds[_index].versions.indexWhere(
      (v) => v == version,
    );
    if (index == -1) return;
    Navigator.pushNamed(
      context,
      '/version_setting',
      arguments: {'version': version},
    );
  }

  /// 添加目录 / 分类：
  /// - 桌面端：选一个游戏目录，命名后加入版本折叠，目录下已有版本自动扫描进去
  /// - 移动端：新建分类——权限受限无法自由选目录，改为在应用目录下创建同名文件夹
  Future<void> _addNewFold() async {
    final path = await PathSelector.selectDirectory();
    if (path == null || !mounted) return;

    // 检查是否为存在的文件夹
    if (!await Directory(path).exists()) {
      if (mounted) {
        addNotice(icon: Icons.close, title: '添加失败', content: '所选路径不是存在的文件夹');
      }
      return;
    }

    final defaultTag = path.split(Platform.pathSeparator).last;
    if (!mounted) return;
    final tag = await showAnimatedDialog<String>(
      context: context,
      pageBuilder: (_, _, _) => TagInputDialog(
        title: '添加新目录',
        label: '目录名称',
        defaultText: defaultTag,
        validate: (tag) {
          final e = WindowsFileNameValidator.tagValidate(tag);
          if (e != null) return e;
          if (_versionFolds.any((fold) => fold.tag == tag)) return '名称已存在';
          return null;
        },
      ),
    );
    if (tag == null || !mounted) return;

    // 扫描目录内可能的游戏版本，作为新目录的初始版本
    final scanned = await _scanGameVersions(path);
    if (!mounted) return;
    addLog(.info, '已添加目录：$path', tag: 'Version');
    if (scanned.isNotEmpty) {
      addLog(.info, '扫描目录 [$path]：${scanned.length} 个游戏版本', tag: 'Version');
    }
    addNotice(
      icon: Icons.search,
      title: '成功添加目录',
      content: scanned.isNotEmpty ? '在目录中找到${scanned.length} 个游戏版本' : null,
    );
    setState(() {
      _resetRead();
      _versionFolds.add(
        VersionFold(
          tag: tag,
          path: AppPaths.toStoredPath(path),
          versions: scanned,
        ),
      );
      _index = _versionFolds.length - 1;
    });
    await config.save();
    _updateView();
  }

  /// 新建分类（移动端）：在 [AppPaths.versionsFolds] 下创建与 tag 同名的文件夹
  ///
  /// 手机权限受限，无法自由选择管理目录，只能在应用自己的目录下建文件夹，
  /// 因此「添加目录」在移动端表现为「新建分类」，路径固定在应用目录内
  Future<void> _addNewCategory() async {
    final tag = await showAnimatedDialog<String>(
      context: context,
      pageBuilder: (_, _, _) => TagInputDialog(
        title: '新建分类',
        label: '分类名称',
        defaultText: '新的分类',
        validate: (tag) {
          final e = WindowsFileNameValidator.tagValidate(tag);
          if (e != null) return e;
          if (_versionFolds.any((fold) => fold.tag == tag)) return '名称已存在';
          return null;
        },
      ),
    );
    if (tag == null || !mounted) return;

    final folderPath = p.join(AppPaths.versionsFolds, tag);
    try {
      await Directory(folderPath).create(recursive: true);
    } catch (e) {
      addLog(
        .error,
        '创建分类文件夹失败：$folderPath，${removeNewlines('$e')}',
        tag: 'Version',
      );
      if (mounted) {
        addNotice(icon: Icons.close, title: '新建失败', content: '无法在应用目录下创建分类文件夹');
      }
      return;
    }

    addLog(.info, '已新建分类 [$tag]：路径 $folderPath', tag: 'Version');
    setState(() {
      _resetRead();
      _versionFolds.add(
        VersionFold(
          tag: tag,
          path: AppPaths.toStoredPath(folderPath),
          versions: [],
        ),
      );
      _index = _versionFolds.length - 1;
    });
    await config.save();
    _updateView();
  }

  /// 扫描目录内可能的游戏版本：直接 .jar 文件与子目录内的 .jar
  Future<List<Mindustry>> _scanGameVersions(String folderPath) async {
    final result = <Mindustry>[];
    final root = Directory(folderPath);
    if (!await root.exists()) return result;

    await for (final entity in root.list()) {
      if (entity is File && entity.path.toLowerCase().endsWith('.jar')) {
        final version = await _recognizeJar(folderPath, entity.path);
        if (version != null) result.add(version);
        continue;
      }
      if (entity is Directory) {
        await for (final sub in entity.list()) {
          if (sub is File && sub.path.toLowerCase().endsWith('.jar')) {
            final version = await _recognizeJar(folderPath, sub.path);
            if (version != null) result.add(version);
            break;
          }
        }
      }
    }
    return result;
  }

  /// 用 [FileReader] 识别 jar：是 mindustry 则构造版本
  Future<Mindustry?> _recognizeJar(String folderPath, String jarPath) async {
    final reader = await FileReader.fromPath(jarPath);
    final meta = reader.mindustry;
    if (reader.type != ResourceType.mindustry || meta == null) {
      return null;
    }

    final isBe = meta.type == 'bleeding-edge';
    final tag = !isBe
        ? 'v${meta.version} Build ${meta.build}'
        : 'Build ${meta.build}';

    // 隔离与否取设置页的「游戏默认隔离设置」，不再写死
    final isolation = config.setting.launchOptions.isIsolatedByDefault(
      isBe: isBe,
      launcher: LauncherType.mindustry,
    );

    return Mindustry(
      id: const Uuid().v4(),
      launcher: LauncherType.mindustry,
      tag: _uniqueTag(tag),
      // 扫来的是用户自己的本体：数据根外的路径原样记（绝对），根内则记相对
      jarPath: AppPaths.toStoredPath(jarPath),
      path: AppPaths.toStoredPath(folderPath),
      isBe: isBe,
      release: isBe ? meta.build : 'v${meta.build}',
      addTime: DateTime.now(),
      isolation: isolation,
      // 扫来的是用户自己的本体：启动器不复制，删版本时也不碰文件
      bodyIsUserFile: true,
    );
  }

  /// 保证 tag 不与已有目录 / 版本重名
  String _uniqueTag(String tag) {
    final used =
        _versionFolds
            .expand((fold) => fold.versions)
            .map((version) => version.tag)
            .toSet()
          ..addAll(_versionFolds.map((fold) => fold.tag));
    var candidate = tag;
    var i = 1;
    while (used.contains(candidate)) {
      candidate = '$tag(${i++})';
    }
    return candidate;
  }

  /// 导入本地游戏：选一个 Mindustry jar，识别后作为版本加入当前目录（桌面端）
  Future<void> _importLocalGame() async {
    if (!isDesktop) return;

    addLog(.info, '导入外部游戏文件', tag: 'Version');

    final path = await PathSelector.selectFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Mindustry', extensions: ['jar', 'zip']),
      ],
    );
    if (path == null || !mounted) return;

    final reader = await FileReader.fromPath(path);
    if (!mounted) return;

    //具体流程见 importLocalGame（与启动器拖入共用同一套）
    final version = await importLocalGame(
      reader: reader,
      targetFold: _versionFolds[_index],
      context: context,
    );
    if (version == null || !mounted) return;

    _updateView();
  }

  /// 扫描 Steam 版：找出 Steam 库里装着的 Mindustry（本体 `modifier=steam`），
  /// 加进「Steam」专用分类
  ///
  /// 已有同一份本体的记录会被**归一成 Steam 形态**（补上数据目录绑定与 Steam 标记），
  /// 不再多建一条；Steam 装了但库里没有的，提示用户改用「添加新目录」手选
  Future<void> _scanSteamVersions() async {
    if (!isDesktop) return;

    addLog(.info, '扫描 Steam 版', tag: 'Steam');
    final installs = await SteamLibrary.detect();
    if (!mounted) return;

    if (installs.isEmpty) {
      addLog(.warning, '没有检测到 Steam 版 Mindustry', tag: 'Steam');
      addNotice(
        icon: Icons.search_off,
        title: '没找到 Steam 版',
        content: '确认 Steam 里装过 Mindustry；装在别处可以改用「添加新目录」指到它的安装目录',
      );
      return;
    }

    final added = <String>[];
    final refreshed = <String>[];
    for (final install in installs) {
      final result = await SteamVersion.addOrRefresh(install: install);
      (result.created ? added : refreshed).add(result.version.tag);
    }
    if (!mounted) return;

    setState(() {
      final index = _versionFolds.indexWhere(
        (fold) => fold.tag == SteamVersion.foldTag,
      );
      // 跳到别的分类：读到的行不一定是那个目录的，回到骨架重读
      if (index != -1 && index != _index) _resetRead();
      if (index != -1) _index = index;
    });
    _updateView();
    addNotice(
      icon: Icons.sports_esports,
      title: '找到 ${installs.length} 个 Steam 版',
      content: [
        if (added.isNotEmpty) '已加入：${added.join('、')}',
        if (refreshed.isNotEmpty) '已刷新：${refreshed.join('、')}',
      ].join('\n'),
    );
  }

  /// 当前分类 + 只看收藏过滤后的行，按读取时排好的顺序
  ///
  /// 行数据只存 id / 路径标签，版本记录每次按 id 关联回来，所以收藏与选中态
  /// 永远是配置里的那一份，不会读到旧值
  List<(Mindustry, _VersionEntry)> _visibleEntries() {
    final entries = _read;
    if (entries == null || _versionFolds.isEmpty) return const [];
    final byId = {
      for (final version in _versionFolds[_index].versions) version.id: version,
    };
    final result = <(Mindustry, _VersionEntry)>[];
    for (final entry in entries) {
      final version = byId[entry.id];
      if (version == null) continue;
      if (_likeOnly && !version.like) continue;
      if (!_matchesCategory(version, _category)) continue;
      result.add((version, entry));
    }
    return result;
  }

  bool _matchesCategory(Mindustry version, int category) {
    return switch (category) {
      1 => !version.isBe && version.launcher != LauncherType.copper,
      2 => version.launcher == LauncherType.copper,
      3 => version.isBe,
      _ => true,
    };
  }

  int _countCategory(int category) {
    return _versionFolds[_index].versions
        .where((version) => _matchesCategory(version, category))
        .length;
  }

  /// 分类切换：旧内容退场 + 新内容入场
  void _setCategory(int category) {
    if (category == _category) return;
    setState(() {
      _beginExit();
      _category = category;
    });
  }

  /// 只看收藏：与切分类同一套换内容动画
  void _toggleLikeOnly() {
    setState(() {
      _beginExit();
      _likeOnly = !_likeOnly;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isPortrait = AppBreakpoints.isPortraitLayout(
      MediaQuery.sizeOf(context),
    );
    final pagePadding = isPortrait ? AppSpacing.group : AppSpacing.section;

    // 竖屏底部浮岛的避让由外壳的导航器内衬负责（AppShell 已按
    // ShellBottomNav.reservedHeight 让出高度），页面只补自己的页内衬
    return MainPageLayout(
      page: CuListView(
        padding: EdgeInsets.fromLTRB(
          pagePadding,
          pagePadding,
          pagePadding,
          AppSpacing.section,
        ),
        children: [
          _buildFoldPanel(isPortrait),
          const SizedBox(height: AppSpacing.group),
          _buildCategoryTabs(isPortrait),
          const SizedBox(height: AppSpacing.related),
          _buildVersionPanel(isPortrait),
        ],
      ),
    );
  }

  /// 目录卡：目录身份（左）+ 数量 / 导入 / 目录操作（右）+ 目录切换胶囊
  ///
  /// 一张卡同时装「当前目录是谁」与「换成哪个」：竖屏窗口矮，分开摆会白占一行
  Widget _buildFoldPanel(bool isPortrait) {
    final fold = _versionFolds[_index];
    final liked = fold.versions.where((version) => version.like).length;

    return CuFrostedPanel(
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.panelShape,
      padding: const EdgeInsets.all(AppSpacing.group),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.group,
        children: [
          Row(
            spacing: AppSpacing.group,
            children: [
              _buildFoldIcon(),
              Expanded(
                child: _buildFoldIdentity(fold, isPortrait, liked),
              ),
              if (!isPortrait) _buildFoldCounts(fold, liked),
              if (!isPortrait && isDesktop)
                CuButton(
                  kind: CuButtonKind.plain,
                  icon: Icons.file_upload_outlined,
                  label: '导入',
                  onTap: _importLocalGame,
                ),
              _buildFoldMenu(),
            ],
          ),
          _buildFoldChips(isPortrait),
        ],
      ),
    );
  }

  Widget _buildFoldIcon() {
    final colors = AppColors.of(context);
    return Container(
      width: AppControlHeight.standard,
      height: AppControlHeight.standard,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Icon(
        Icons.folder_outlined,
        size: AppIconSize.item,
        color: colors.itemSecondary,
      ),
    );
  }

  Widget _buildFoldIdentity(VersionFold fold, bool isPortrait, int liked) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isDefault = _index == 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.inline,
      children: [
        Row(
          spacing: AppSpacing.related,
          children: [
            Flexible(
              child: Text(
                fold.tag,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleLarge?.copyWith(
                  color: colors.itemPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            CuBadge(
              label: isDefault ? '默认' : '自定义',
              tone: isDefault ? CuBadgeTone.accent : CuBadgeTone.neutral,
            ),
          ],
        ),
        Text(
          formatPathForWrap(fold.resolvedPath),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodySmall?.copyWith(
            color: colors.itemHint,
            fontFamily: 'Consolas',
            fontFamilyFallback: const ['Courier New', 'monospace'],
          ),
        ),
        // 竖屏没有独立的数量列，并进路径下一行
        if (isPortrait)
          Text(
            '${fold.versions.length} 个版本 · $liked 个收藏',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
          ),
      ],
    );
  }

  Widget _buildFoldCounts(VersionFold fold, int liked) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: AppSpacing.inline,
      children: [
        Text(
          '${fold.versions.length} 个版本',
          maxLines: 1,
          style: textTheme.bodyMedium?.copyWith(color: colors.itemPrimary),
        ),
        Text(
          '$liked 个收藏',
          maxLines: 1,
          style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
        ),
      ],
    );
  }

  Widget _buildFoldMenu() {
    return CuMenuButton(
      hint: '目录操作',
      items: [
        CuMenuItem(
          icon: Icons.drive_file_rename_outline,
          label: '重命名目录',
          onSelected: () => _renameFold(_index),
        ),
        if (_index != 0)
          CuMenuItem(
            icon: Icons.delete_outline,
            label: '删除目录',
            danger: true,
            onSelected: () => _deleteFold(_index),
          ),
        CuMenuItem(
          icon: Icons.create_new_folder_outlined,
          label: isDesktop ? '添加新目录' : '新建分类',
          onSelected: isDesktop ? _addNewFold : _addNewCategory,
        ),
        if (isDesktop) ...[
          CuMenuItem(
            icon: Icons.file_upload_outlined,
            label: '导入本地游戏',
            onSelected: _importLocalGame,
          ),
          CuMenuItem(
            icon: Icons.sports_esports,
            label: '扫描 Steam 版',
            onSelected: _scanSteamVersions,
          ),
        ],
      ],
    );
  }

  /// 目录切换带：点一下就地换目录，比藏进菜单更容易被发现
  ///
  /// 竖屏不显示每个目录的版本数：窄窗里那一串计数会把导航挤到第二行
  Widget _buildFoldChips(bool isPortrait) {
    return Wrap(
      spacing: AppSpacing.related,
      runSpacing: AppSpacing.tight,
      children: [
        for (var i = 0; i < _versionFolds.length; i++)
          _buildFoldChip(i, showCount: !isPortrait),
        _buildAddFoldChip(),
      ],
    );
  }

  Widget _buildFoldChip(int index, {required bool showCount}) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final fold = _versionFolds[index];
    final selected = index == _index;
    final pending = index == _pendingFoldIndex;

    return CuPressable(
      selected: selected,
      selectedColor: colors.selectedBackground,
      onTap: () => _switchFold(index),
      borderRadius: AppRadius.controlShape,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.related,
        vertical: AppSpacing.tight + AppSpacing.inline,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.tight,
        children: [
          Icon(
            selected ? Icons.folder_rounded : Icons.folder_outlined,
            size: AppIconSize.inline,
            color: selected ? colors.interactive : colors.itemSecondary,
          ),
          Text(
            fold.tag,
            maxLines: 1,
            style: textTheme.labelMedium?.copyWith(
              color: selected ? colors.itemPrimary : colors.itemSecondary,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
          if (pending)
            SizedBox(
              width: AppIconSize.inline - AppSpacing.tight,
              height: AppIconSize.inline - AppSpacing.tight,
              child: CircularProgressIndicator(
                strokeWidth: 1.5,
                color: colors.accentText,
              ),
            )
          else if (showCount)
            Text(
              '${fold.versions.length}',
              maxLines: 1,
              style: textTheme.labelSmall?.copyWith(
                color: selected ? colors.accentText : colors.itemHint,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAddFoldChip() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return CuPressable(
      onTap: isDesktop ? _addNewFold : _addNewCategory,
      borderRadius: AppRadius.controlShape,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.related,
        vertical: AppSpacing.tight + AppSpacing.inline,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.tight,
        children: [
          Icon(
            Icons.add_rounded,
            size: AppIconSize.inline,
            color: colors.itemSecondary,
          ),
          Text(
            isDesktop ? '新目录' : '新分类',
            style: textTheme.labelMedium?.copyWith(color: colors.itemSecondary),
          ),
        ],
      ),
    );
  }

  /// 分类标签：下划线式，横线跟着选中项滑（[CuTabBar] 自带 180ms 过渡）
  ///
  /// 「只看收藏」挂在标签栏右端：它和分类一样是筛选，同一行不用再多一行标题；
  /// 竖屏宽度不够带计数，标签只留名字
  Widget _buildCategoryTabs(bool isPortrait) {
    final names = const ['全部', '原版', 'Copper', '测试'];
    return CuTabBar(
      tabs: [
        for (var i = 0; i < names.length; i++)
          isPortrait ? names[i] : '${names[i]} (${_countCategory(i)})',
      ],
      value: _category,
      onTap: _setCategory,
      trailing: _buildLikeToggle(isPortrait),
    );
  }

  /// 只看收藏：横屏带计数，竖屏只剩星标（宽度让给四个分类）
  Widget _buildLikeToggle(bool isPortrait) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final liked = _versionFolds[_index].versions
        .where((version) => version.like)
        .length;

    final toggle = CuPressable(
      selected: _likeOnly,
      selectedColor: colors.selectedBackground,
      onTap: _toggleLikeOnly,
      borderRadius: AppRadius.controlShape,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.related,
        vertical: AppSpacing.tight,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.tight,
        children: [
          Icon(
            _likeOnly ? Icons.star_rounded : Icons.star_outline_rounded,
            size: AppIconSize.inline,
            color: _likeOnly ? colors.interactive : colors.itemSecondary,
          ),
          if (!isPortrait)
            Text(
              '收藏 $liked',
              style: textTheme.labelMedium?.copyWith(
                color: _likeOnly ? colors.itemPrimary : colors.itemSecondary,
              ),
            ),
        ],
      ),
    );

    if (!isPortrait) return toggle;
    return HintLayer(hint: '只看收藏（$liked 个）', child: toggle);
  }

  /// 版本卡：分类在标签栏上，卡里只有内容
  ///
  /// 骨架 / 空态 / 行列表共用同一块卡片；换内容时旧的那份留在退场层上淡出，
  /// 新的那份按行错峰进场
  Widget _buildVersionPanel(bool isPortrait) {
    final exiting = _exitingContent;

    return CuFrostedPanel(
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.panelShape,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            KeyedSubtree(
              key: ValueKey(_contentEpoch),
              child: _buildContent(isPortrait: isPortrait),
            ),
            if (exiting != null)
              IgnorePointer(
                child: FadeTransition(opacity: _exitOpacity, child: exiting),
              ),
          ],
        ),
      ),
    );
  }

  /// [animate] 为 false 时是给退场层拍的静态快照：不带入场动画、骨架也不呼吸
  Widget _buildContent({required bool isPortrait, bool animate = true}) {
    if (_read == null) return _buildSkeleton(isPortrait, animate: animate);

    final rows = _visibleEntries();
    if (rows.isEmpty) return _buildEmptyState(isPortrait);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++)
          _buildRow(
            index: i,
            last: i == rows.length - 1,
            isPortrait: isPortrait,
            row: rows[i],
            animate: animate,
          ),
      ],
    );
  }

  Widget _buildRow({
    required int index,
    required bool last,
    required bool isPortrait,
    required (Mindustry, _VersionEntry) row,
    required bool animate,
  }) {
    final (version, entry) = row;
    final isCurrent = config.versionOptions.selectedVersion == version;
    final rowWidget = VersionRow(
      version: version,
      current: isCurrent,
      selected: isCurrent,
      showPath: !isPortrait,
      pathLabel: entry.jarLabel,
      showDivider: !last,
      onTap: () => _select(version),
      onToggleLike: () => _collect(version),
      menuItems: _buildRowMenu(version),
    );
    if (!animate) return rowWidget;

    return AppearItem(
      duration: _rowEnterDuration,
      delayMs: _rowEnterBaseDelayMs + index * _rowEnterStepDelayMs,
      // 行从下方 12% 处升起：比横向位移更容易看出「一行一行进来」
      offset: const Offset(0, 0.12),
      // 行的淡入用 easeOutCubic：默认的 reboundIn 会冲过 1 再回落，透明度上读起来是抖的
      curve: Curves.easeOutCubic,
      child: rowWidget,
    );
  }

  /// 行尾「⋯」：版本设置 / 新建变体 / 删除版本
  List<CuMenuItem> _buildRowMenu(Mindustry version) {
    return [
      CuMenuItem(
        icon: Icons.settings_outlined,
        label: '版本设置',
        onSelected: () => _popToSettingOf(version),
      ),
      CuMenuItem(
        icon: Icons.copy_all,
        label: '新建变体',
        onSelected: () async {
          final created = await createVersionVariant(
            source: version,
            context: context,
          );
          if (created == null || !mounted) return;
          _updateView();
        },
      ),
      CuMenuItem(
        icon: Icons.delete_outline,
        label: '删除版本',
        danger: true,
        onSelected: () => _delete(version),
      ),
    ];
  }

  /// 骨架行数与真实条数一致（clamp 1~6），读完前后面板高度不变
  Widget _buildSkeleton(bool isPortrait, {required bool animate}) {
    final count = _versionFolds[_index].versions.length.clamp(1, 6);
    if (animate) {
      return VersionSkeletonList(count: count, showPath: !isPortrait);
    }

    // 快照不需要呼吸：固定相位，退场这段时间里不再驱动任何动画
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < count; i++)
          VersionRowSkeleton(
            pulse: 0.5,
            showPath: !isPortrait,
            showDivider: i < count - 1,
          ),
      ],
    );
  }

  Widget _buildEmptyState(bool isPortrait) {
    return SizedBox(
      height: isPortrait ? 180 : 200,
      child: CuEmptyState(
        icon: Icons.inbox_outlined,
        title: _likeOnly ? '还没有收藏的版本' : '这个分类下还没有版本',
        message: _likeOnly
            ? '点版本行右侧的星标就能把常用版本收进来'
            : '导入本地游戏，或添加一个已有游戏目录',
        action: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.related,
          children: [
            if (isDesktop)
              CuButton(
                label: '导入本地游戏',
                icon: Icons.file_upload_outlined,
                onTap: _importLocalGame,
              ),
            CuButton(
              kind: CuButtonKind.plain,
              label: isDesktop ? '添加新目录' : '新建分类',
              icon: Icons.create_new_folder_outlined,
              onTap: isDesktop ? _addNewFold : _addNewCategory,
            ),
          ],
        ),
      ),
    );
  }
}
