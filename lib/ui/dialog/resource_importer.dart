import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/selection/drag_select_list.dart';
import 'package:copper_launcher/ui/components/tile/rebound_list_tile.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/data/models.dart'
    show Mindustry, allModsDirPathsIn, modsDirPathIn;
import 'package:copper_launcher/ui/dialog/local_game_import_dialog.dart';
import 'package:copper_launcher/domain/mod_install.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../util/format/string_cleaner.dart';
import '../../util/io/file_reader.dart';
import '../../util/io/log.dart';
import '../../util/format/path_format.dart';
import '../feature/images.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

bool isImporting = false;

///弹出本地资源导入对话框
///
///列表里带**游戏本体**（Mindustry jar）时不开资源列表，而是走建版本流程
///（[importLocalGame]）：游戏本体不是"资源"，它有 tag 命名、隔离设置这些自己的事
///
///返回是否成功导入了至少一个资源；同屏只允许一个导入流程
Future<bool> showResourceImporter(
  List<String> files, {
  Mindustry? mindustry,
  bool allowTargetSelection = false,
}) async {
  if (isImporting) return true;
  if (files.isEmpty) return false;

  //识别放在前面：游戏本体要在这里分流，常规资源也省得在弹窗里再读一遍盘
  final readers = await _readResources(files);

  //一个都没识别出来：不进导入页（空列表没意义），只弹窗说一声
  if (readers.isEmpty) {
    final navContext = PageKeyProvider.shellKey.currentContext;
    final content = unrecognizedMessage(files);
    if (navContext != null && navContext.mounted) {
      unawaited(
        CuDialog.show(
          navContext,
          kind: CuDialogKind.content,
          title: AppL10n.current.impNothingTitle,
          message: content,
          actions: [
            CuDialogAction(label: AppL10n.current.commonGotIt, style: CuDialogActionStyle.primary),
          ],
        ),
      );
    } else {
      addNotice(icon: CuIcons.info, title: AppL10n.current.impNothingTitle, content: content);
    }
    return false;
  }

  FileReader? gameReader;
  for (final reader in readers) {
    if (reader.type == ResourceType.mindustry) {
      gameReader = reader;
      break;
    }
  }
  if (gameReader != null) return _importGameInstead(readers, gameReader);

  //v126 之前的版本游戏读不到外部指定的数据目录（数据实际在 `<dataPath>/Mindustry`），
  //固定目标时直接拒绝；允许选目标（冷启动 / 全局拖入）时回退为未指定让用户改选
  if (!allowTargetSelection && mindustry != null && !mindustry.supportsResourceImport) {
    addNotice(
      icon: CuIcons.error,
      title: AppL10n.current.impUnsupportedTitle,
      content: AppL10n.current.impUnsupportedPre126(mindustry.tag),
      duration: const Duration(seconds: 6),
    );
    return false;
  }

  final navContext = PageKeyProvider.shellKey.currentContext;
  if (navContext == null || !navContext.mounted) {
    return false;
  }

  isImporting = true;

  final result = Completer<bool>();
  final importerKey = GlobalKey<ResourceImporterState>();
  final revision = ValueNotifier<int>(0);
  //等弹窗路由关闭（点遮罩 / Esc / 返回键同样算关闭）而不是只等 Completer，
  //否则非正常关闭时 onFinished 不会被调用，导入锁永远解不开
  try {
    await CuDialog.showPanel<void>(
      navContext,
      title: AppL10n.current.impDialogTitle,
      icon: CuIcons.upload,
      maxWidth: 620,
      contentMaxHeight: MediaQuery.sizeOf(navContext).height * 0.65,
      builder: (_) => ResourceImporter(
        key: importerKey,
        readers: readers,
        mindustry: (allowTargetSelection && mindustry != null && !mindustry.supportsResourceImport)
            ? null
            : mindustry,
        allowTargetSelection: allowTargetSelection,
        revision: revision,
        onFinished: (imported) {
          if (!result.isCompleted) result.complete(imported);
        },
      ),
      footerBuilder: (dialogContext) => _ResourceImporterFooter(
        dialogContext: dialogContext,
        importerKey: importerKey,
        revision: revision,
        onCancel: () {
          if (!result.isCompleted) result.complete(false);
          Navigator.of(dialogContext).pop();
        },
      ),
    );
  } finally {
    isImporting = false;
    revision.dispose();
  }

  if (!result.isCompleted) return false;
  return await result.future;
}

///把文件路径识别成资源，识别不出的（`type == null`）直接丢掉
Future<List<FileReader>> _readResources(List<String> files) async {
  final readers = <FileReader>[];
  for (final path in files) {
    final reader = await FileReader.fromPath(path);
    if (reader.type == null) continue;
    readers.add(reader);
  }
  return readers;
}

///全都识别不出来时的提示文案：列前三个文件名，多了报个数
///
/// 支持的类型：游戏本体、模组（原版 / Copper）、地图、蓝图
@visibleForTesting
String unrecognizedMessage(List<String> files) {
  const maxListed = 3;
  final shown = files.take(maxListed).map((path) => p.basename(path)).join('、');
  final more = files.length > maxListed ? AppL10n.current.impMoreFiles(files.length) : '';
  return AppL10n.current.impUnrecognized(shown, more);
}

///Copper 模组导入到不走加载器的版本时的警告；不需要警告时返回 null
///
/// Copper 原生模组只有走加载器的版本会读（放在 `<数据目录>/copper/mods`），
/// 导进原版版本等于白拷一份，导入前先说清楚
@visibleForTesting
String? copperModWarning({
  required int copperModCount,
  required Mindustry? version,
}) {
  if (copperModCount <= 0) return null;
  if (version == null) {
    return AppL10n.current.impCopperModNoVersion;
  }
  if (version.isViaLoader) return null;
  return AppL10n.current.impCopperModVanillaWarn(version.tag, copperModCount);
}

///列表里有游戏本体：这趟只建一个版本（多个本体只取第一个，其余提示未处理），
///建好后若还带着 mod / 地图 / 蓝图，问一句要不要顺手导进刚建的版本
Future<bool> _importGameInstead(
  List<FileReader> readers,
  FileReader gameReader,
) async {
  if (isImporting) return true;
  isImporting = true;

  Mindustry? version;
  try {
    version = await promptAndImportLocalGame(reader: gameReader);
  } finally {
    //先解锁：下面「导入其余资源」还要走 showResourceImporter
    isImporting = false;
  }

  if (version == null) return false;

  final games = readers.where((r) => r.type == ResourceType.mindustry).length;
  final others = [
    for (final reader in readers)
      if (reader.type != null && reader.type != ResourceType.mindustry)
        reader.path,
  ];

  addNotice(
    icon: CuIcons.checkCircle,
    title: AppL10n.current.impImportGameTitle,
    content: games > 1
        ? AppL10n.current.impGameImportedMore(version.tag, games - 1)
        : AppL10n.current.impGameImportedDone(version.tag),
  );

  final navContext = PageKeyProvider.shellKey.currentContext;
  if (others.isNotEmpty && navContext != null && navContext.mounted) {
    unawaited(
      CuDialog.show(
        navContext,
        kind: CuDialogKind.confirm,
        title: AppL10n.current.impExtraResTitle(others.length),
        message: AppL10n.current.impExtraResMsg(version.tag),
        actions: [
          CuDialogAction(label: AppL10n.current.commonCancel),
          CuDialogAction(
            label: AppL10n.current.impImportTogetherBtn,
            style: CuDialogActionStyle.primary,
            onTap: () =>
                unawaited(showResourceImporter(others, mindustry: version)),
          ),
        ],
      ),
    );
  }
  return true;
}

class ResourceImporter extends StatefulWidget {
  const ResourceImporter({
    super.key,
    required this.readers,
    required this.onFinished,
    this.mindustry,
    this.allowTargetSelection = false,
    this.availableTargets,
    this.revision,
  });

  ///已识别好的资源：识别在 [showResourceImporter] 里做（列表含游戏本体时会被分流，
  ///根本走不到这个弹窗）
  final List<FileReader> readers;

  ///目标游戏版本：提供时导入到该版本的独立数据目录（版本隔离感知）
  final Mindustry? mindustry;

  ///是否在弹窗顶部显示目标版本选择器（冷启动 / 分享导入 / 全局拖入用）
  final bool allowTargetSelection;

  ///可选的目标版本列表；不传时从 `config.versionOptions` 读取支持导入的版本
  final List<Mindustry>? availableTargets;

  ///导入流程结束时回调（是否成功导入至少一个资源）
  final ValueChanged<bool> onFinished;

  ///状态变化版本号，供外层底部操作栏联动刷新
  final ValueNotifier<int>? revision;

  @override
  State<ResourceImporter> createState() => ResourceImporterState();
}

class ResourceImporterState extends State<ResourceImporter> {
  final List<FileReader> importList = [];

  ///每个资源的勾选状态（默认全选）
  final Set<int> _selected = {};

  bool _importing = false;

  ///当前选中的目标版本；null 表示导入默认数据目录
  Mindustry? _targetVersion;

  ///可选择的目标版本（已过滤不支持资源导入的 v126 之前版本）
  late final List<Mindustry> _targetOptions = _resolveTargetOptions();

  List<Mindustry> _resolveTargetOptions() {
    if (!widget.allowTargetSelection) return const [];
    final source = widget.availableTargets ??
        [
          for (final fold in config.versionOptions.versionFolds)
            ...fold.versions,
        ];
    return [
      for (final version in source)
        if (version.supportsResourceImport) version,
    ];
  }

  @override
  void initState() {
    super.initState();
    _targetVersion = widget.mindustry;
    init();
  }

  void init() {
    importList.addAll(widget.readers);
    importList.sort((a, b) {
      if (a.type == ResourceType.mindustry) return -1;
      if (b.type == ResourceType.mindustry) return 1;
      if (a.type == ResourceType.mod) return -1;
      if (b.type == ResourceType.mod) return 1;
      if (a.type == ResourceType.mapSave) return -1;
      if (b.type == ResourceType.mapSave) return 1;
      if (a.type == ResourceType.schematic) return -1;
      if (b.type == ResourceType.schematic) return 1;
      return 0;
    });
    _selected.addAll([for (var i = 0; i < importList.length; i++) i]);
    setState(() {});
  }

  bool get _allSelected => _selected.length == importList.length;

  int get selectedCount => _selected.length;
  int get totalCount => importList.length;
  bool get allSelected => _allSelected;
  bool get importing => _importing;

  void _notifyRevision() {
    widget.revision?.value++;
  }

  /// Copper 模组导进不走加载器的版本时提醒一句（不会报错，只是白拷一份）
  String? get _copperModWarning => copperModWarning(
    copperModCount: importList.where((r) => r.mod?.copper ?? false).length,
    version: _targetVersion,
  );

  ///导入的目标数据目录；[Mindustry.dataPath] 本身是版本隔离感知的——
  ///隔离版本用它自己的数据目录，未隔离 / 没指定版本用默认游戏数据目录
  String get _targetDataPath =>
      _targetVersion?.dataPath ?? AppPaths.defaultGameData ?? '';

  ///指定了目标版本但它没开隔离：资源会落到默认数据目录
  bool get _isTargetNotIsolated =>
      _targetVersion != null && !_targetVersion!.isolation;

  ///去重时要在哪些目录里找同一个 mod 的旧文件：目标数据目录的两个模组目录
  List<String> get _targetModsDirs {
    final dataPath = _targetVersion?.dataPath ?? AppPaths.defaultGameData;
    if (dataPath == null || dataPath.isEmpty) return const [];
    return allModsDirPathsIn(dataPath);
  }

  ///目标数据目录的 settings.bin：判断旧版本是不是「游戏内禁用但文件名没改」
  String? get _targetSettingsPath {
    final dataPath = _targetVersion?.dataPath ?? AppPaths.defaultGameData;
    if (dataPath == null || dataPath.isEmpty) return null;
    return p.join(dataPath, 'settings.bin');
  }

  ///把 [source] 复制到 [dirPath]，同名文件自动加序号，不覆盖已有内容；
  ///返回 null 表示复制成功，否则为失败原因（与 [_importOne] 的返回值契约一致）
  Future<String?> _copyInto(String dirPath, String source) async {
    try {
      final target = Directory(dirPath);
      if (!target.existsSync()) target.createSync(recursive: true);

      final name = source.split(Platform.pathSeparator).last;
      final dot = name.lastIndexOf('.');
      final stem = dot < 0 ? name : name.substring(0, dot);
      final ext = dot < 0 ? '' : name.substring(dot);

      var dest = '$dirPath${Platform.pathSeparator}$name';
      var index = 1;
      while (File(dest).existsSync()) {
        dest = '$dirPath${Platform.pathSeparator}$stem ($index)$ext';
        index++;
      }
      await File(source).copy(dest);
      //导入到哪去了是对账的关键，成功失败都记一条
      addLog(.info, '导入资源：$source → $dest', tag: 'Import');
      return null;
    } catch (error) {
      addLog(
        .error,
        '导入资源失败：$source，${removeNewlines('$error')}',
        tag: 'Import',
      );
      return AppL10n.current.impCopyFailed('$error');
    }
  }

  ///把单个资源导入对应目录，返回 null 表示成功，否则为失败原因；
  ///[knownMods] / [modStates] 是批量导入时复用的一次扫描与启用态，装完会更新
  Future<String?> _importOne(
    FileReader reader, {
    List<InstalledModFile>? knownMods,
    Map<String, bool>? modStates,
  }) async {
    //目标数据目录：指定版本 → 该版本的独立数据目录（版本隔离感知）；
    //未指定 → 默认游戏数据目录
    final gameData = _targetVersion?.dataPath ?? AppPaths.defaultGameData;
    switch (reader.type) {
      case ResourceType.mod:
        final mod = reader.mod;
        if (mod == null) return AppL10n.current.impNoDataDir;
        final modPath = mod.path;
        if (modPath == null || gameData == null) {
          return AppL10n.current.impNoDataDir;
        }
        //同一个 mod 只留这一份新文件：旧版本文件先删掉（不比版本号），
        //Copper 原生模组要进 `<数据目录>/copper/mods`，原版模组进 `mods`
        try {
          await installModFile(
            sourcePath: modPath,
            mod: mod,
            targetDirPath: modsDirPathIn(gameData, copper: mod.copper),
            modsDirs: _targetModsDirs,
            tempDirPath: p.join(gameData, 'tmp'),
            known: knownMods,
            modStates: modStates,
          );
          return null;
        } catch (error) {
          addLog(
            .error,
            '导入模组失败：$modPath，${removeNewlines('$error')}',
            tag: 'Import',
          );
          return AppL10n.current.impCopyFailed('$error');
        }
      case ResourceType.mapSave:
        if (reader.mapSave?.path == null || gameData == null) {
          return AppL10n.current.impNoDataDir;
        }
        return await _copyInto(
          '$gameData${Platform.pathSeparator}maps',
          reader.mapSave!.path!,
        );
      case ResourceType.schematic:
        if (reader.schematic?.path == null || gameData == null) {
          return AppL10n.current.impNoDataDir;
        }
        return await _copyInto(
          '$gameData${Platform.pathSeparator}schematics',
          reader.schematic!.path!,
        );
      case ResourceType.mindustry:
        //分流后走不到这里：列表里有游戏本体时 showResourceImporter 直接去建版本了
        return (Platform.isAndroid || Platform.isIOS)
            ? AppL10n.current.impGameUseImportGameMobile
            : AppL10n.current.impGameUseImportGameDesktop;
      case ResourceType.settings:
        return AppL10n.current.impSettingsUnsupported;
      case null:
        return AppL10n.current.impUnrecognizedResource;
    }
  }

  Future<void> importSelected() => _importSelected();

  Future<void> _importSelected() async {
    if (_importing || _selected.isEmpty) return;
    _importing = true;
    setState(() {});
    _notifyRevision();

    addLog(
      .info,
      '开始导入 ${_selected.length} 个资源，目标目录：$_targetDataPath',
      tag: 'Import',
    );

    //模组要跨两个目录去重，一批里可能导入多个模组：扫一次复用，别每个文件都重扫
    final knownMods =
        _selected.any((index) => importList[index].type == ResourceType.mod)
        ? await scanInstalledMods(_targetModsDirs)
        : null;
    final modStates = knownMods == null
        ? null
        : await readInstalledModStates(_targetSettingsPath);

    var ok = 0;
    final failures = <String>[];
    for (final index in _selected) {
      final reader = importList[index];
      final error = await _importOne(
        reader,
        knownMods: knownMods,
        modStates: modStates,
      );
      if (error == null) {
        ok++;
      } else {
        failures.add('${reader.type?.name ?? AppL10n.current.commonUnknown}：$error');
      }
    }

    if (failures.isEmpty) {
      addLog(.info, '导入完成：成功 $ok 个', tag: 'Import');
    } else {
      addLog(
        .warning,
        '导入完成：成功 $ok 个，失败 ${failures.length} 个；${failures.join('；')}',
        tag: 'Import',
      );
    }

    _importing = false;
    if (!mounted) return;
    _notifyRevision();

    addNotice(
      icon: ok > 0 ? CuIcons.checkCircle : CuIcons.error,
      title: AppL10n.current.impDoneTitle,
      content: failures.isEmpty
          ? AppL10n.current.impDoneAllOk(ok)
          : AppL10n.current.impDonePartial(ok, failures.length, failures.join('；')),
      duration: const Duration(seconds: 6),
    );

    if (ok > 0) {
      widget.onFinished(true);
      Navigator.pop(context);
    } else {
      setState(() {});
    }
  }

  ///全选 / 取消全选
  void toggleAllSelected() {
    setState(() {
      if (_allSelected) {
        _selected.clear();
      } else {
        _selected.addAll([for (var i = 0; i < importList.length; i++) i]);
      }
    });
    _notifyRevision();
  }

  ///点击瓦片切换该项的选中态（拖动连续选择走 [DragSelectList] 的 onToggle）
  void _toggleSelected(int index) {
    setState(() {
      _selected.contains(index)
          ? _selected.remove(index)
          : _selected.add(index);
    });
    _notifyRevision();
  }

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);

    if (importList.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: CuSpace.sm,
      children: [
        if (widget.allowTargetSelection && _targetOptions.isNotEmpty)
          _buildTargetSelector(context, skin),
        if (!Platform.isAndroid && !Platform.isIOS)
          Text(
            AppLocalizations.of(context).impTargetDir(formatPathForWrap(_targetDataPath)),
            style: CuType.caption.copyWith(color: skin.textSecondary),
          ),
        if (_isTargetNotIsolated)
          Text(
            AppLocalizations.of(context).impUnisolatedWarn,
            style: CuType.caption.copyWith(color: skin.textSecondary),
          ),
        if (_copperModWarning case final warning?)
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: skin.danger.withAlpha(((skin.dark ? 0.16 : 0.11) * 255).round()),
              borderRadius: BorderRadius.circular(CuRadius.control),
              border: Border.all(
                color: skin.danger.withAlpha(((skin.dark ? 0.42 : 0.36) * 255).round()),
              ),
            ),
            child: Row(
              spacing: CuSpace.sm,
              children: [
                Icon(
                  CuIcons.warning,
                  size: 18,
                  color: skin.dangerText,
                ),
                Expanded(
                  child: Text(
                    warning,
                    style: CuType.caption.copyWith(color: skin.dangerText),
                  ),
                ),
              ],
            ),
          ),
        DragSelectList(
          itemCount: importList.length,
          selected: _selected,
          itemSpacing: 4,
          onToggle: (index, selected) {
            setState(() {
              selected ? _selected.add(index) : _selected.remove(index);
            });
            _notifyRevision();
          },
          itemBuilder: (context, index, _) => _buildResourceTile(index),
        ),
      ],
    );
  }

  ///目标版本选择器：冷启动 / 分享导入 / 全局拖入时可直接改选目标版本
  Widget _buildTargetSelector(BuildContext context, CuSkin skin) {
    final l10n = AppLocalizations.of(context);
    final selectedId = _targetVersion != null &&
            _targetOptions.any((v) => v.id == _targetVersion!.id)
        ? _targetVersion!.id
        : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Text(
          l10n.impTargetSelectLabel,
          style: CuType.caption.copyWith(color: skin.textSecondary),
        ),
        CuSelect<String>(
          key: const ValueKey('resource_importer_target_select'),
          value: selectedId,
          expanded: true,
          enabled: !_importing,
          options: [
            for (final version in _targetOptions)
              CuSelectOption<String>(
                value: version.id,
                label: version.tag,
                subtitle: [
                  version.displayRelease,
                  if (version.isViaLoader) 'Copper',
                  if (!version.isolation) l10n.impTargetUnisolated,
                ].join(' · '),
                icon: version.isViaLoader
                    ? CuIcons.copperLoader
                    : CuIcons.gamepad,
              ),
            CuSelectOption<String>(
              value: '',
              label: l10n.impTargetDefaultDir,
              icon: CuIcons.folder,
            ),
          ],
          onChanged: (value) {
            Mindustry? next;
            if (value.isNotEmpty) {
              for (final version in _targetOptions) {
                if (version.id == value) {
                  next = version;
                  break;
                }
              }
            }
            setState(() => _targetVersion = next);
          },
        ),
      ],
    );
  }

  ///单个资源瓦片：按类型给图标与信息，选中态与列表联动
  Widget _buildResourceTile(int index) {
    final theme = Theme.of(context);
    final reader = importList[index];
    final checked = _selected.contains(index);

    switch (reader.type) {
      case null:
        return const SizedBox.shrink();
      case ResourceType.mindustry:
        final mindustry = reader.mindustry!;
        return ReboundListTile(
          selected: checked,
          elevation: checked ? 1 : 0,
          onTap: () => _toggleSelected(index),
          leading: Image.asset(Images.mindustry),
          title: Text(
            'Mindustry v${mindustry.version}',
            style: theme.textTheme.bodyMedium,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'build ${mindustry.build}  (${mindustry.type})',
                style: theme.textTheme.bodySmall,
              ),
              Text(
                (Platform.isAndroid || Platform.isIOS) ? p.basename(mindustry.path ?? '') : formatPathForWrap(mindustry.path ?? ''),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        );
      case ResourceType.mod:
        final mod = reader.mod!;

        Widget leading;
        final icon = mod.icon;
        if (icon == null) {
          leading = Icon(CuIcons.helpCircle, size: 48);
        } else {
          leading = ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Image.memory(icon, height: 48, width: 48),
          );
        }

        return ReboundListTile(
          selected: checked,
          elevation: checked ? 1 : 0,
          onTap: () => _toggleSelected(index),
          leading: leading,
          title: Text(
            AppLocalizations.of(context).impItemModMeta(mod.copper ? AppLocalizations.of(context).impTypeCopperMod : AppLocalizations.of(context).impTypeMod, generalizeText(mod.name), generalizeText(mod.author)),
            style: theme.textTheme.bodyMedium,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppLocalizations.of(context).impItemModVersion(mod.version, mod.minGameVersion),
                style: theme.textTheme.bodySmall,
              ),
              Text((Platform.isAndroid || Platform.isIOS) ? p.basename(mod.path ?? '') : formatPathForWrap(mod.path ?? '')),
            ],
          ),
        );
      case ResourceType.mapSave:
        final mapState = reader.mapSave!;
        return ReboundListTile(
          selected: checked,
          elevation: checked ? 1 : 0,
          onTap: () => _toggleSelected(index),
          leading: Icon(CuIcons.map, size: 48),
          title: Text(
            AppLocalizations.of(context).impItemMapMeta(generalizeText(mapState.name), generalizeText(mapState.author)),
            style: theme.textTheme.bodyMedium,
          ),
          subtitle: Text(
            (Platform.isAndroid || Platform.isIOS) ? p.basename(mapState.path ?? '') : formatPathForWrap(mapState.path ?? ''),
            style: theme.textTheme.bodySmall,
          ),
        );
      case ResourceType.schematic:
        final schematic = reader.schematic!;
        return ReboundListTile(
          selected: checked,
          elevation: checked ? 1 : 0,
          onTap: () => _toggleSelected(index),
          leading: Icon(CuIcons.paste, size: 48),
          title: Text(
            AppLocalizations.of(context).impItemSchematicMeta(generalizeText(schematic.name), generalizeText(schematic.author)),
            style: theme.textTheme.bodyMedium,
          ),
          subtitle: Text(
            (Platform.isAndroid || Platform.isIOS) ? p.basename(schematic.path ?? '') : formatPathForWrap(schematic.path ?? ''),
            style: theme.textTheme.bodySmall,
          ),
        );
      case ResourceType.settings:
        return ReboundListTile(
          leading: Icon(CuIcons.settings, size: 48),
          title: Text(AppLocalizations.of(context).impSettingsItemTitle, style: theme.textTheme.bodyMedium),
          subtitle: Text((Platform.isAndroid || Platform.isIOS) ? p.basename(reader.path) : formatPathForWrap(reader.path)),
        );
    }
  }
}

class _ResourceImporterFooter extends StatelessWidget {
  const _ResourceImporterFooter({
    required this.dialogContext,
    required this.importerKey,
    required this.revision,
    required this.onCancel,
  });

  final BuildContext dialogContext;
  final GlobalKey<ResourceImporterState> importerKey;
  final ValueNotifier<int> revision;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    return ValueListenableBuilder<int>(
      valueListenable: revision,
      builder: (context, _, _) {
        final state = importerKey.currentState;
        final selectedCount = state?.selectedCount ?? 0;
        final totalCount = state?.totalCount ?? 0;
        final allSelected = state?.allSelected ?? false;
        final importing = state?.importing ?? false;

        final leading = Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: CuSpace.sm,
          runSpacing: CuSpace.xs,
          children: [
            Text(
              AppLocalizations.of(context).impSelectedCount(selectedCount, totalCount),
              style: CuType.caption.copyWith(color: skin.textSecondary),
            ),
            if (totalCount > 0)
              CuButton(
                label: allSelected ? AppLocalizations.of(context).vsActionDeselectAll : AppLocalizations.of(context).vsActionSelectAll,
                icon: allSelected
                    ? CuIcons.removeSelection
                    : CuIcons.selectAll,
                kind: CuButtonKind.quiet,
                enabled: !importing,
                onTap: () => importerKey.currentState?.toggleAllSelected(),
              ),
          ],
        );

        final actions = Wrap(
          alignment: WrapAlignment.end,
          spacing: CuSpace.sm,
          runSpacing: CuSpace.sm,
          children: [
            CuButton(
              label: AppLocalizations.of(context).commonCancel,
              icon: CuIcons.close,
              kind: CuButtonKind.plain,
              enabled: !importing,
              onTap: onCancel,
            ),
            CuButton(
              label: importing ? AppLocalizations.of(context).impImportingBtn : AppLocalizations.of(context).impImportSelectedBtn(selectedCount),
              icon: CuIcons.checkCircle,
              kind: CuButtonKind.solid,
              enabled: !importing && selectedCount > 0,
              onTap: () => importerKey.currentState?.importSelected(),
            ),
          ],
        );

        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 420) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: CuSpace.sm,
                children: [
                  leading,
                  Align(alignment: Alignment.centerRight, child: actions),
                ],
              );
            }
            return Row(
              children: [
                leading,
                const Spacer(),
                actions,
              ],
            );
          },
        );
      },
    );
  }
}
