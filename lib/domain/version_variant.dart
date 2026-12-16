import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/local_game_importer.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/tasks/loader_download_task.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/validate/windows_file_name_validator.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/domain/app_feedback.dart';

/// 变体可以从源版本继承的数据（数据目录下的条目）
enum VersionDataKind {
  mods('模组', 'mods'),
  copperMods('Copper 模组', 'copper/mods'),
  saves('存档', 'saves'),
  maps('地图', 'maps'),
  schematics('蓝图', 'schematics'),
  settings('游戏设置', 'settings.bin');

  const VersionDataKind(this.label, this.entryName);

  final String label;

  ///数据目录里的条目名：多数是单层目录，Copper 模组在 `copper/mods`
  final String entryName;

  ///在某个数据目录下对应的路径
  String pathIn(String dataPath) =>
      p.joinAll([dataPath, ...entryName.split('/')]);

  bool get isDirectory => this != VersionDataKind.settings;
}

/// 以 [source] 为模板新建一个变体版本
///
/// - 与源版本**共用游戏本体**（同一个 `jarPath`，删除时由 [VersionOptions.deleteVersion]
///   按引用计数决定要不要删文件），新 tag + 新目录
/// - 默认**开隔离**：不隔离的话新版本会继续用全局数据目录，跟源版本混在一起，"区分"就不成立
/// - [inherit] 里的数据从源版本的数据目录**拷贝**过去（拷贝而非链接：Windows 下目录符号
///   链接要开发者模式或管理员权限）
/// - [launcher] / [launcherPath] 用于「换一种启动方式建一个版本」：不传就与源版本一致
/// - [pendingLoader] 是「还在后台下载的 loader」：变体弹窗先开、用户在填名字与继承的
///   时候它在下；点「创建」时若还没下完就先通知一声再等它，下完用真实路径建版本
///   （失败就不建版本）
///
/// 返回新建的版本；用户取消时返回 null
Future<Mindustry?> createVersionVariant({
  required Mindustry source,
  VersionFold? targetFold,
  BuildContext? context,
  LauncherType? launcher,
  String? launcherPath,
  LoaderDownloadTask? pendingLoader,
  String tagSuffix = '副本',
  String dialogTitle = '新建变体',
}) async {
  //不传 launcher 就是照抄源版本（含它用的 loader）；传了则以传入的为准
  final targetLauncher = launcher ?? source.launcher;
  var targetLauncherPath = launcher == null
      ? source.launcherPath
      : launcherPath;

  final options = await _showVariantDialog(
    context: context,
    source: source,
    usedTags: versionTags(),
    tagSuffix: tagSuffix,
    title: dialogTitle,
    launcher: targetLauncher,
  );
  if (options == null) return null;

  // 选的是远程 loader：弹窗期间它在后台下，这里等它（点创建时可能还没下完）
  if (pendingLoader != null) {
    if (pendingLoader.status == TaskStatus.process) {
      AppFeedback.notify(
        icon: FeedbackIcon.download,
        title: '等待加载器下载',
        content: 'Copper Loader ${pendingLoader.tag} 下完就建版本',
      );
    }
    try {
      targetLauncherPath = await pendingLoader.done;
    } catch (e) {
      AppFeedback.notify(
        icon: FeedbackIcon.close,
        title: '加载器没下下来',
        content: '没有创建版本：稍后再试，或改选本地 jar',
      );
      addLog(
        .warning,
        '变体创建中止：加载器没下下来（${removeNewlines('$e')}）',
        tag: 'Version',
      );
      return null;
    }
  }

  final fold = targetFold ?? _foldOf(source);
  final version = Mindustry(
    id: const Uuid().v4(),
    launcher: targetLauncher,
    launcherPath: targetLauncherPath,
    loaderArgs: source.loaderArgs,
    tag: options.tag,
    jarPath: source.jarPath,
    isBe: source.isBe,
    path: fold.path,
    release: source.release,
    addTime: DateTime.now(),
    // Steam 版：本体与数据目录都跟着 Steam（变体换成 Copper 加载器也一样）
    isolation: source.steam ? false : true,
    versionNumber: source.versionNumber,
    steam: source.steam,
    externalDataPath: source.externalDataPath,
    bodyIsUserFile: source.bodyIsUserFile,
  );

  //先把数据拷好再入账：拷一半失败时不会留下一个"记录已有、数据不全"的版本
  final copied = <String>[];
  for (final kind in options.inherit) {
    final count = await _inheritFrom(source, version, kind);
    if (count > 0) copied.add('${kind.label}（$count 项）');
  }

  fold.versions.add(version);
  config.save();
  final launcherLabel = targetLauncher == LauncherType.copper ? 'Copper' : '原版';
  addLog(
    .info,
    '新建变体 [${version.tag}]：本体与 [${source.tag}] 共用，启动方式 $launcherLabel，'
    '数据目录 ${version.dataPath}，继承${copied.isEmpty ? '无' : copied.join('、')}',
    tag: 'Version',
  );
  AppFeedback.notify(
    icon: FeedbackIcon.checkBox,
    title: '已新建变体',
    content: '[${version.tag}]（$launcherLabel）',
  );
  return version;
}

/// [version] 所在的 fold：变体默认跟源版本放一起；找不到就用默认文件夹
VersionFold _foldOf(Mindustry version) {
  for (final fold in config.versionOptions.versionFolds) {
    if (fold.versions.any((it) => it.id == version.id)) return fold;
  }
  return defaultVersionFold();
}

/// 把 [kind] 对应的数据从源版本拷到新版本，返回拷进来的条目数（用例入口）
@visibleForTesting
Future<int> inheritVersionData(
  Mindustry source,
  Mindustry target,
  VersionDataKind kind,
) => _inheritFrom(source, target, kind);

Future<int> _inheritFrom(
  Mindustry source,
  Mindustry target,
  VersionDataKind kind,
) async {
  final from = kind.pathIn(source.dataPath);
  final to = kind.pathIn(target.dataPath);

  // 源与目标共用同一份数据目录（Steam 版的变体）：没什么可继承，自己拷自己还会写坏
  if (p.normalize(from) == p.normalize(to)) return 0;

  if (kind.isDirectory) return _copyDirectory(from, to);

  final file = File(from);
  if (!await file.exists()) return 0;
  await Directory(target.dataPath).create(recursive: true);
  await file.copy(to);
  return 1;
}

/// 递归拷贝目录，返回拷贝的文件数（目标已存在的同名文件跳过，不覆盖）
Future<int> _copyDirectory(String from, String to) async {
  final source = Directory(from);
  if (!await source.exists()) return 0;

  var copied = 0;
  await for (final entity in source.list(recursive: true, followLinks: false)) {
    final target = p.join(to, p.relative(entity.path, from: source.path));
    if (entity is Directory) {
      await Directory(target).create(recursive: true);
      continue;
    }
    if (entity is! File) continue;
    final dest = File(target);
    if (await dest.exists()) continue;
    await dest.parent.create(recursive: true);
    await entity.copy(target);
    copied++;
  }
  return copied;
}

/// 新建变体的参数弹窗：新 tag + 要继承哪几类数据
Future<({String tag, Set<VersionDataKind> inherit})?> _showVariantDialog({
  BuildContext? context,
  required Mindustry source,
  required Set<String> usedTags,
  required LauncherType launcher,
  String tagSuffix = '副本',
  String title = '新建变体',
}) async {
  final targetContext = context ?? PageKeyProvider.shellKey.currentContext;
  if (targetContext == null) return null;
  final state = _VariantDialogStateModel(
    source: source,
    usedTags: usedTags,
    launcher: launcher,
    tagSuffix: tagSuffix,
  );
  try {
    return await CuDialog.showPanel<({String tag, Set<VersionDataKind> inherit})>(
      targetContext,
      title: title,
      icon: Icons.call_split_rounded,
      message: '游戏本体与 [${source.tag}] 共用，新版本默认开启存档隔离',
      maxWidth: 460,
      builder: (_) => _VariantDialogBody(state: state),
      footerBuilder: (dialogContext) =>
          _VariantDialogFooter(dialogContext: dialogContext, state: state),
    );
  } finally {
    state.dispose();
  }
}

///给用例留的构造入口：弹窗类是私有的，测试里没法直接 new
@visibleForTesting
Widget buildVariantDialogForTest({
  required Mindustry source,
  required Set<String> usedTags,
  LauncherType launcher = LauncherType.mindustry,
  String tagSuffix = '副本',
}) => _VariantDialog(
  source: source,
  usedTags: usedTags,
  launcher: launcher,
  tagSuffix: tagSuffix,
);

/// 用例入口：完整走一遍参数弹窗并返回结果，但不落盘
@visibleForTesting
Future<({String tag, Set<VersionDataKind> inherit})?> showVariantDialogForTest({
  required BuildContext context,
  required Mindustry source,
  required Set<String> usedTags,
  LauncherType launcher = LauncherType.mindustry,
}) => _showVariantDialog(
  context: context,
  source: source,
  usedTags: usedTags,
  launcher: launcher,
);

class _VariantDialogStateModel extends ChangeNotifier {
  _VariantDialogStateModel({
    required this.source,
    required this.usedTags,
    required this.launcher,
    this.tagSuffix = '副本',
  }) : tag = '${source.tag} $tagSuffix' {
    _sourceHasCopperMods = _hasCopperMods(source);
    error = _validate(tag);
  }

  final Mindustry source;
  final Set<String> usedTags;
  final LauncherType launcher;
  final String tagSuffix;

  String tag;
  String? error;
  bool _sourceHasCopperMods = false;

  void updateTag(String value) {
    tag = value;
    error = _validate(value);
    notifyListeners();
  }

  ///默认继承哪几类
  final Set<VersionDataKind> inherit = {
    VersionDataKind.saves,
    VersionDataKind.maps,
    VersionDataKind.schematics,
    VersionDataKind.settings,
  };

  ///源版本的数据目录里有没有 Copper 模组（只看顶层有没有东西，不用读完）
  static bool _hasCopperMods(Mindustry source) {
    final directory = Directory(
      VersionDataKind.copperMods.pathIn(source.dataPath),
    );
    if (!directory.existsSync()) return false;
    return directory.listSync().isNotEmpty;
  }

  ///校验标签：按去空格后的值判断（输入法常会带出首尾空格），
  ///创建时用的也是去空格后的值，两边保持一致
  String? _validate(String tag) {
    final trimmed = tag.trim();
    final err = WindowsFileNameValidator.tagValidate(trimmed);
    if (err != null) return err;
    if (usedTags.contains(trimmed)) return '名称已存在';
    return null;
  }

  ///能继承的种类
  ///
  /// Copper 模组只在**从 Copper 版本建 Copper 版本**、且源版本确实有 Copper 模组时才列：
  /// 别的组合要么用不上它，要么搬过去也是空的
  List<VersionDataKind> get kinds => [
    for (final kind in VersionDataKind.values)
      if (kind != VersionDataKind.copperMods ||
          (launcher == LauncherType.copper &&
              source.isViaLoader &&
              _sourceHasCopperMods))
        kind,
  ];

  void toggleKind(VersionDataKind kind) {
    if (!inherit.remove(kind)) {
      inherit.add(kind);
    }
    notifyListeners();
  }
}

class _VariantDialog extends StatefulWidget {
  const _VariantDialog({
    required this.source,
    required this.usedTags,
    required this.launcher,
    this.tagSuffix = '副本',
  });

  final Mindustry source;
  final Set<String> usedTags;
  final LauncherType launcher;
  final String tagSuffix;

  @override
  State<_VariantDialog> createState() => _VariantDialogState();
}

class _VariantDialogState extends State<_VariantDialog> {
  late final _VariantDialogStateModel _state = _VariantDialogStateModel(
    source: widget.source,
    usedTags: widget.usedTags,
    launcher: widget.launcher,
    tagSuffix: widget.tagSuffix,
  );

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CuDialog<({String tag, Set<VersionDataKind> inherit})>(
      kind: CuDialogKind.content,
      title: '新建变体',
      icon: Icons.call_split_rounded,
      message: '游戏本体与 [${widget.source.tag}] 共用，新版本默认开启存档隔离',
      maxWidth: 460,
      content: _VariantDialogBody(state: _state),
      footerBuilder: (dialogContext) =>
          _VariantDialogFooter(dialogContext: dialogContext, state: _state),
    );
  }
}

class _VariantDialogBody extends StatefulWidget {
  const _VariantDialogBody({required this.state});

  final _VariantDialogStateModel state;

  @override
  State<_VariantDialogBody> createState() => _VariantDialogBodyState();
}

class _VariantDialogBodyState extends State<_VariantDialogBody> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.state.tag,
  );

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => widget.state.updateTag(_controller.text));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        return Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TemplateSpace.md,
            children: [
              CuTextField(
                label: '新版本标签',
                controller: _controller,
                error: widget.state.error,
                autofocus: true,
              ),
              Text(
                '要继承的数据',
                style: TemplateType.caption.copyWith(color: skin.textSecondary),
              ),
              Wrap(
                spacing: TemplateSpace.sm,
                runSpacing: TemplateSpace.sm,
                children: [
                  for (final kind in widget.state.kinds)
                    CuButton(
                      label: kind.label,
                      icon: widget.state.inherit.contains(kind)
                          ? CuIcons.check
                          : null,
                      kind: widget.state.inherit.contains(kind)
                          ? CuButtonKind.solid
                          : CuButtonKind.plain,
                      onTap: () => widget.state.toggleKind(kind),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _VariantDialogFooter extends StatelessWidget {
  const _VariantDialogFooter({
    required this.dialogContext,
    required this.state,
  });

  final BuildContext dialogContext;
  final _VariantDialogStateModel state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: TemplateSpace.sm,
            runSpacing: TemplateSpace.sm,
            children: [
              CuButton(
                label: '取消',
                icon: CuIcons.close,
                kind: CuButtonKind.plain,
                onTap: () => Navigator.pop(dialogContext),
              ),
              CuButton(
                label: '创建',
                icon: CuIcons.check,
                kind: CuButtonKind.solid,
                enabled: state.error == null,
                onTap: () {
                  Navigator.pop(dialogContext, (
                    tag: state.tag.trim(),
                    inherit: {...state.inherit},
                  ));
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
