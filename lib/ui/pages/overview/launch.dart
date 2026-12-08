import 'dart:async';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_models.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/domain/crash/crash_diagnosis.dart';
import 'package:copper_launcher/domain/game_instance.dart';
import 'package:copper_launcher/domain/game_session.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/cloud_sync_task.dart';
import 'package:copper_launcher/domain/tasks/launch_mindustry_task.dart';
import 'package:copper_launcher/domain/tasks/takeover_session_task.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_bottom_sheet_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/pages/overview/home_board.dart';
import 'package:copper_launcher/ui/pages/overview/home_drifting_grid.dart';
import 'package:copper_launcher/ui/pages/overview/home_guide_strip.dart';
import 'package:copper_launcher/ui/pages/overview/home_launch_dock.dart';
import 'package:copper_launcher/ui/pages/overview/version_setting.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/format/time_since.dart';
import 'package:copper_launcher/util/game_process_watch.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

/// 主页：漂移网格画布 + 模数栅格看板 + 可切换样式的底部启动区
class LaunchPage extends StatefulWidget {
  const LaunchPage({super.key});

  @override
  State<StatefulWidget> createState() => _LaunchPageState();
}

class _LaunchPageState extends State<LaunchPage> {
  /// 为右上角悬浮工具栏预留的右侧空白，防止看板卡片与之重合
  static const _boardRightReserve = 200.0;

  /// 为底部启动区预留的底部空间
  static const _boardBottomReserve = 88.0;
  static const _defaultDockHeight = 72.0;

  final GlobalKey _desktopDockKey = GlobalKey();
  double _ownedToastReserve = 0;
  double _ownedNoticeReserve = 0;
  bool _avoidanceSyncScheduled = false;

  late HomeDockStyle _dockStyle;
  late List<HomeBoardCardId> _enabledBoardCards;
  late Map<HomeBoardCardId, HomeBoardCardSpan> _boardCardSpans;
  bool _editingBoard = false;
  StreamSubscription<List<Task>>? _taskSub;
  LaunchMindustryTask? _observedLaunchTask;
  String? _lastObservedVersionId;
  String? _sawLaunchingTaskId;
  String? _successHoldTaskId;
  Timer? _successHoldTimer;
  String? _autoShownErrorTaskId;
  String? _resetErrorTaskId;
  String? _pendingLaunchVersionId;
  bool _hasActiveExternalSession = false;
  HomeLaunchButtonState _launchButtonState = HomeLaunchButtonState.idle;

  static const _boardSpansConfigKey = 'home_board_spans';

  /// 选中版本来源：config 持有单一事实
  Mindustry? get _selectedVersion => config.versionOptions.selectedVersion;

  bool get _hasAnyVersion => config.versionOptions.versionFolds.any(
    (fold) => fold.versions.isNotEmpty,
  );

  @override
  void initState() {
    super.initState();
    _dockStyle = HomeDockStyle.fromStorageKey(
      config.setting.personalizationOptions.homeDockStyle,
    );
    _enabledBoardCards = _readBoardCards();
    _boardCardSpans = _readBoardSpans();
    _lastObservedVersionId = _selectedVersion?.id;
    config.versionOptions.selectedVersionNotifier.addListener(
      _onSelectedVersionChanged,
    );
    _taskSub = taskManager.stream.listen((_) => _syncLaunchState());
    _syncLaunchState();
    unawaited(_refreshExternalSession());
    HomeDriftingGrid.syncFromConfig();
  }

  @override
  void dispose() {
    _taskSub?.cancel();
    _taskSub = null;
    _successHoldTimer?.cancel();
    _successHoldTimer = null;
    _observedLaunchTask?.removeListener(_onObservedLaunchTaskChanged);
    _observedLaunchTask = null;
    config.versionOptions.selectedVersionNotifier.removeListener(
      _onSelectedVersionChanged,
    );
    final toastOwned = _ownedToastReserve;
    final noticeOwned = _ownedNoticeReserve;
    _ownedToastReserve = 0;
    _ownedNoticeReserve = 0;
    if (toastOwned > 0 || noticeOwned > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (toastOwned > 0 &&
            ToastManager.extraBottomReserve.value == toastOwned) {
          ToastManager.extraBottomReserve.value = 0;
        }
        if (noticeOwned > 0 &&
            NotificationManager.extraBottomReserve.value == noticeOwned) {
          NotificationManager.extraBottomReserve.value = 0;
        }
      });
    }
    super.dispose();
  }

  void _scheduleOverlayAvoidanceSync({
    required bool isPortrait,
    required bool isCurrent,
  }) {
    if (_avoidanceSyncScheduled) return;
    _avoidanceSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _avoidanceSyncScheduled = false;
      if (!mounted) return;
      _syncOverlayAvoidance(isPortrait: isPortrait, isCurrent: isCurrent);
    });
  }

  void _syncOverlayAvoidance({
    required bool isPortrait,
    required bool isCurrent,
  }) {
    final shouldAvoid = isCurrent && !isPortrait;
    var dockReserve = 0.0;
    if (shouldAvoid) {
      final renderBox =
          _desktopDockKey.currentContext?.findRenderObject() as RenderBox?;
      final dockHeight = (renderBox != null && renderBox.hasSize)
          ? renderBox.size.height
          : _defaultDockHeight;
      dockReserve = dockHeight + AppSpacing.related;
    }

    final targetToast =
        (shouldAvoid && _dockStyle == HomeDockStyle.island) ? dockReserve : 0.0;
    final targetNotice =
        (shouldAvoid &&
            (_dockStyle == HomeDockStyle.cornerPod ||
                _dockStyle == HomeDockStyle.splitAnchors))
        ? dockReserve
        : 0.0;

    if (targetToast > 0) {
      _ownedToastReserve = targetToast;
      if (ToastManager.extraBottomReserve.value != targetToast) {
        ToastManager.extraBottomReserve.value = targetToast;
      }
    } else if (_ownedToastReserve > 0) {
      if (ToastManager.extraBottomReserve.value == _ownedToastReserve) {
        ToastManager.extraBottomReserve.value = 0;
      }
      _ownedToastReserve = 0;
    }

    if (targetNotice > 0) {
      _ownedNoticeReserve = targetNotice;
      if (NotificationManager.extraBottomReserve.value != targetNotice) {
        NotificationManager.extraBottomReserve.value = targetNotice;
      }
    } else if (_ownedNoticeReserve > 0) {
      if (NotificationManager.extraBottomReserve.value == _ownedNoticeReserve) {
        NotificationManager.extraBottomReserve.value = 0;
      }
      _ownedNoticeReserve = 0;
    }
  }

  List<HomeBoardCardId> _readBoardCards() {
    final parsed = <HomeBoardCardId>[];
    for (final key in config.setting.personalizationOptions.homeBoardCards) {
      final id = HomeBoardCardId.fromStorageKey(key);
      if (id != null && !parsed.contains(id)) parsed.add(id);
    }
    return parsed;
  }

  Map<HomeBoardCardId, HomeBoardCardSpan> _readBoardSpans() {
    final raw = config.setting.customSetting[_boardSpansConfigKey];
    final result = <HomeBoardCardId, HomeBoardCardSpan>{};
    if (raw is Map) {
      for (final entry in raw.entries) {
        final id = HomeBoardCardId.fromStorageKey('${entry.key}');
        final span = HomeBoardCardSpan.fromStorageKey(entry.value);
        if (id != null && span != null) {
          result[id] = span;
        }
      }
    }
    return result;
  }

  void _saveBoardCards(List<HomeBoardCardId> next) {
    setState(() => _enabledBoardCards = next);
    config.setting.personalizationOptions.homeBoardCards = next
        .map((item) => item.storageKey)
        .toList();
    config.save();
  }

  void _saveBoardSpans(Map<HomeBoardCardId, HomeBoardCardSpan> next) {
    setState(() => _boardCardSpans = next);
    config.setting.customSetting[_boardSpansConfigKey] = {
      for (final entry in next.entries)
        entry.key.storageKey: entry.value.storageKey,
    };
    config.save();
  }

  void _setDockStyle(HomeDockStyle next) {
    if (_dockStyle == next) return;
    setState(() => _dockStyle = next);
    config.setting.personalizationOptions.homeDockStyle = next.storageKey;
    config.save();
  }

  void _toggleBoardCard(HomeBoardCardId id) {
    final next = List<HomeBoardCardId>.of(_enabledBoardCards);
    if (next.contains(id)) {
      next.remove(id);
    } else {
      // 保留用户拖拽后的自定义顺序，新加入的卡片排在末尾
      next.add(id);
    }
    _saveBoardCards(next);
  }

  void _reorderBoardCard(int oldIndex, int newIndex) {
    if (oldIndex < 0 ||
        oldIndex >= _enabledBoardCards.length ||
        newIndex < 0 ||
        newIndex >= _enabledBoardCards.length ||
        oldIndex == newIndex) {
      return;
    }
    final next = List<HomeBoardCardId>.of(_enabledBoardCards);
    final moved = next.removeAt(oldIndex);
    next.insert(newIndex, moved);
    _saveBoardCards(next);
  }

  void _toggleBoardCardSpan(HomeBoardCardId id) {
    final next = Map<HomeBoardCardId, HomeBoardCardSpan>.of(_boardCardSpans);
    final current = next[id] ?? id.defaultSpan;
    next[id] = current.toggled;
    _saveBoardSpans(next);
  }

  void _toggleEditBoard() {
    setState(() => _editingBoard = !_editingBoard);
  }

  void _showAddCardMenu(BuildContext buttonContext) {
    final hidden = HomeBoardCardId.values
        .where((id) => !_enabledBoardCards.contains(id))
        .toList();
    if (hidden.isEmpty) return;
    _showMenuBelow(buttonContext, [
      const ContextMenuHeader('添加看板卡片'),
      for (final card in hidden)
        ContextMenuAction(
          icon: card.icon,
          label: card.label,
          onSelected: () => _toggleBoardCard(card),
        ),
    ]);
  }

  void _toggleGrid() {
    HomeDriftingGrid.setEnabled(!HomeDriftingGrid.enabledNotifier.value);
  }

  /// 最近游玩过的其他版本（不含当前选中），按最近启动时间倒序，最多 5 个
  List<Mindustry> _recentVersions() {
    final versions = config.versionOptions.versionFolds
        .expand((fold) => fold.versions)
        .where(
          (version) =>
              version.id != _selectedVersion?.id &&
              version.lastLaunchTime != null,
        )
        .toList();
    versions.sort((a, b) => b.lastLaunchTime!.compareTo(a.lastLaunchTime!));
    return versions.take(5).toList();
  }

  void _selectVersion(Mindustry version) {
    config.versionOptions.selectedVersion = version;
    config.save();
  }

  void _openVersionSelect() {
    Navigator.pushNamed(context, '/version_select');
  }

  void _openVersionSetting() {
    final version = _selectedVersion;
    if (version == null) return;
    Navigator.pushNamed(
      context,
      versionSettingPageRouteKey,
      arguments: {'version': version},
    );
  }

  void _openVersionCloudSetting() {
    final version = _selectedVersion;
    if (version == null) return;
    Navigator.pushNamed(
      context,
      versionSettingPageRouteKey,
      arguments: {'version': version, 'initialSection': 2},
    );
  }

  void _openAccountDrawer() {
    Scaffold.maybeOf(context)?.openDrawer();
  }

  void _onSelectedVersionChanged() {
    final nextId = _selectedVersion?.id;
    if (nextId != _lastObservedVersionId) {
      _lastObservedVersionId = nextId;
      _sawLaunchingTaskId = null;
      _successHoldTaskId = null;
      _successHoldTimer?.cancel();
      _successHoldTimer = null;
      _autoShownErrorTaskId = null;
      _resetErrorTaskId = null;
      _pendingLaunchVersionId = null;
      _hasActiveExternalSession = false;
      unawaited(_refreshExternalSession());
    }
    _syncLaunchState();
  }

  void _onObservedLaunchTaskChanged() {
    if (!mounted) return;
    _syncLaunchState();
  }

  Future<void> _refreshExternalSession() async {
    final version = _selectedVersion;
    if (version == null) {
      if (_hasActiveExternalSession && mounted) {
        _hasActiveExternalSession = false;
        _syncLaunchState();
      }
      return;
    }
    var active = false;
    try {
      final sessions = await GameSessionStore.active();
      active = sessions.any((s) => s.versionId == version.id && s.isActive);
    } catch (_) {
      active = false;
    }
    if (!mounted || _selectedVersion?.id != version.id) return;
    if (active != _hasActiveExternalSession) {
      _hasActiveExternalSession = active;
      _syncLaunchState();
    }
  }

  CloudSyncTask? _activeCloudSyncFor(Mindustry version) {
    for (final task in taskManager.currentTasks.whereType<CloudSyncTask>()) {
      if (task.versionTag == version.tag && task.status == TaskStatus.process) {
        return task;
      }
    }
    return null;
  }

  LaunchMindustryTask? _activeLaunchTaskFor(Mindustry version) {
    for (final task
        in taskManager.currentTasks.whereType<LaunchMindustryTask>()) {
      if (task.mindustry.id == version.id &&
          task.status == TaskStatus.process) {
        return task;
      }
    }
    return null;
  }

  LaunchMindustryTask? _latestFailedLaunchTaskFor(Mindustry version) {
    LaunchMindustryTask? latest;
    for (final task
        in taskManager.currentTasks.whereType<LaunchMindustryTask>()) {
      if (task.mindustry.id != version.id) continue;
      if (task.status == TaskStatus.process) continue;
      latest = task;
    }
    if (latest == null) return null;
    if (latest.status == TaskStatus.failed ||
        latest.lastDiagnosis?.fatal == true) {
      return latest;
    }
    return null;
  }

  void _attachObservedLaunchTask(LaunchMindustryTask? task) {
    if (identical(_observedLaunchTask, task)) return;
    _observedLaunchTask?.removeListener(_onObservedLaunchTaskChanged);
    _observedLaunchTask = task;
    _observedLaunchTask?.addListener(_onObservedLaunchTaskChanged);
  }

  void _syncLaunchState() {
    if (!mounted) return;
    final version = _selectedVersion;
    if (version == null) {
      _attachObservedLaunchTask(null);
      if (_launchButtonState != HomeLaunchButtonState.idle) {
        setState(() => _launchButtonState = HomeLaunchButtonState.idle);
      }
      return;
    }

    final activeLaunch = _activeLaunchTaskFor(version);
    _attachObservedLaunchTask(activeLaunch);

    final syncTask = _activeCloudSyncFor(version);
    late final HomeLaunchButtonState nextState;

    if (syncTask != null) {
      nextState = HomeLaunchButtonState.syncing;
    } else if (activeLaunch != null) {
      if (_pendingLaunchVersionId == version.id) {
        _pendingLaunchVersionId = null;
      }
      if (activeLaunch is! TakeoverSessionTask &&
          !activeLaunch.reachedMainMenu) {
        _sawLaunchingTaskId = activeLaunch.id;
        nextState = HomeLaunchButtonState.launching;
      } else if (_sawLaunchingTaskId == activeLaunch.id &&
          _successHoldTaskId != activeLaunch.id) {
        _successHoldTaskId = activeLaunch.id;
        _successHoldTimer?.cancel();
        _successHoldTimer = Timer(const Duration(milliseconds: 2500), () {
          if (!mounted) return;
          _syncLaunchState();
        });
        nextState = HomeLaunchButtonState.launchedSuccess;
      } else if (_successHoldTaskId == activeLaunch.id &&
          (_successHoldTimer?.isActive ?? false)) {
        nextState = HomeLaunchButtonState.launchedSuccess;
      } else {
        nextState = HomeLaunchButtonState.running;
      }
    } else if (_pendingLaunchVersionId == version.id) {
      nextState = HomeLaunchButtonState.launching;
    } else if (_hasActiveExternalSession) {
      nextState = HomeLaunchButtonState.running;
    } else {
      final failedTask = _latestFailedLaunchTaskFor(version);
      if (failedTask != null && _resetErrorTaskId != failedTask.id) {
        nextState = HomeLaunchButtonState.error;
        if (_autoShownErrorTaskId != failedTask.id) {
          _autoShownErrorTaskId = failedTask.id;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || _selectedVersion?.id != version.id) return;
            _showLaunchErrorDialog(version, failedTask);
          });
        }
      } else {
        nextState = HomeLaunchButtonState.idle;
      }
    }

    if (nextState != _launchButtonState) {
      setState(() => _launchButtonState = nextState);
    }
  }

  void _launchSelectedVersion() {
    final version = _selectedVersion;
    if (version == null) return;
    if (_activeLaunchTaskFor(version) != null) return;
    final failedTask = _latestFailedLaunchTaskFor(version);
    if (failedTask != null) {
      _resetErrorTaskId = failedTask.id;
    }
    _pendingLaunchVersionId = version.id;
    HomeDriftingGrid.triggerRouteBoost();
    unawaited(
      GameInstance.launch(version).whenComplete(() {
        if (!mounted) return;
        if (_pendingLaunchVersionId == version.id) {
          _pendingLaunchVersionId = null;
          _syncLaunchState();
        }
      }),
    );
    _syncLaunchState();
  }

  void _handleSyncingSingleTap() {
    showToast(text: '云存档同步中，双击强制启动游戏', icon: Icons.sync_rounded);
  }

  Future<void> _handleSyncingDoubleTap() async {
    final version = _selectedVersion;
    if (version == null) return;
    _pendingLaunchVersionId = version.id;
    _syncLaunchState();
    final syncTask = _activeCloudSyncFor(version);
    if (syncTask != null) {
      syncTask.cancel();
      try {
        await syncTask.done;
      } catch (_) {}
    }
    if (!mounted ||
        _selectedVersion?.id != version.id ||
        _activeLaunchTaskFor(version) != null) {
      if (_pendingLaunchVersionId == version.id) {
        _pendingLaunchVersionId = null;
        if (mounted) _syncLaunchState();
      }
      return;
    }
    _launchSelectedVersion();
  }

  Future<void> _handleStopRunningConfirm() async {
    final version = _selectedVersion;
    if (version == null) return;
    final activeLaunch = _activeLaunchTaskFor(version);
    if (activeLaunch != null) {
      activeLaunch.cancel();
      _syncLaunchState();
      return;
    }
    var killed = false;
    try {
      final sessions = await GameSessionStore.active();
      for (final session in sessions) {
        if (session.versionId == version.id &&
            session.isActive &&
            session.gamePid != null &&
            GameProcessWatch.kill(session.gamePid!)) {
          killed = true;
        }
      }
    } catch (_) {}
    await _refreshExternalSession();
    if (!mounted) return;
    showToast(
      text: killed ? '已中断运行中的游戏' : '已请求中止当前运行中的游戏会话',
      icon: Icons.stop_circle_outlined,
    );
  }

  void _handleErrorTap() {
    final version = _selectedVersion;
    if (version == null) return;
    final failedTask = _latestFailedLaunchTaskFor(version);
    if (failedTask == null) {
      setState(() => _launchButtonState = HomeLaunchButtonState.idle);
      return;
    }
    _showLaunchErrorDialog(version, failedTask);
  }

  Future<void> _showLaunchErrorDialog(
    Mindustry version,
    LaunchMindustryTask task,
  ) async {
    final diagnosis = task.lastDiagnosis;
    final title = diagnosis?.title ?? '游戏启动出了点问题';
    final detail =
        diagnosis?.detail ?? task.lastErrorMessage ?? '启动失败，请查看运行日志';
    final suggestions = diagnosis?.suggestions ?? const <String>[];
    final excerpt = diagnosis?.evidenceExcerpt;
    final action = diagnosis?.action ?? CrashAction.none;

    final (String primaryLabel, IconData primaryIcon, VoidCallback onPrimary) =
        switch (action) {
          CrashAction.pickJava ||
          CrashAction.raiseMemory ||
          CrashAction.openVersionSettings ||
          CrashAction.reinstallBridge => (
            '打开设置',
            Icons.settings_outlined,
            () => Navigator.pushNamed(
              context,
              versionSettingPageRouteKey,
              arguments: {'version': version, 'initialSection': 0},
            ),
          ),
          CrashAction.disableMod => (
            '管理模组',
            Icons.extension_outlined,
            () => Navigator.pushNamed(
              context,
              versionSettingPageRouteKey,
              arguments: {'version': version, 'initialSection': 1},
            ),
          ),
          CrashAction.openGameLog ||
          CrashAction.openCrashFolder ||
          CrashAction.exportBundle => (
            '查看诊断',
            Icons.article_outlined,
            () => Navigator.pushNamed(
              context,
              versionSettingPageRouteKey,
              arguments: {'version': version, 'initialSection': 3},
            ),
          ),
          CrashAction.none => (
            '重新启动',
            Icons.refresh_rounded,
            _launchSelectedVersion,
          ),
        };

    Widget? body;
    if (suggestions.isNotEmpty || (excerpt != null && excerpt.isNotEmpty)) {
      body = Builder(
        builder: (dialogContext) {
          final skin = cuSkinOf(dialogContext);
          final textTheme = Theme.of(dialogContext).textTheme;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              if (suggestions.isNotEmpty)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.inline,
                  children: [
                    for (final tip in suggestions)
                      Text(
                        '• $tip',
                        style: textTheme.bodySmall?.copyWith(
                          color: skin.textSecondary,
                        ),
                      ),
                  ],
                ),
              if (excerpt != null && excerpt.isNotEmpty)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: skin.sunken,
                    borderRadius: AppRadius.controlShape,
                    border: Border.all(
                      color: skin.border,
                      width: AppBorderWidth.hairline,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.related),
                    child: Text(
                      excerpt,
                      maxLines: 6,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        fontFamily: 'monospace',
                        color: skin.textPrimary,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      );
    }

    await showCuDialog(
      context: context,
      kind: CuDialogKind.warning,
      title: title,
      message: detail,
      content: body,
      maxWidth: 480,
      actions: [
        const CuDialogAction(
          label: '关闭',
          iconOnlyOnNarrow: true,
          hint: '关闭',
        ),
        CuDialogAction(
          label: primaryLabel,
          icon: primaryIcon,
          style: CuDialogActionStyle.primary,
          onTap: () {
            if (mounted) {
              setState(() => _resetErrorTaskId = task.id);
              _syncLaunchState();
            }
            onPrimary();
          },
        ),
      ],
    );
  }

  List<ContextMenuEntry> _buildRecentVersionMenu() {
    final recent = _recentVersions();
    return [
      const ContextMenuHeader('选择版本'),
      if (recent.isEmpty)
        const ContextMenuAction(label: '暂无最近游玩的其他版本', enabled: false)
      else
        for (final version in recent)
          ContextMenuAction(
            leading: Image.asset(
              version.launcher == LauncherType.copper
                  ? Images.copper
                  : Images.mindustry,
              fit: BoxFit.fill,
            ),
            label: version.tag,
            onSelected: () => _selectVersion(version),
          ),
    ];
  }

  void _showDockStyleMenu(BuildContext buttonContext) {
    _showMenuBelow(buttonContext, [
      const ContextMenuHeader('启动区布局'),
      for (final style in HomeDockStyle.values)
        ContextMenuAction(
          icon: style.icon,
          label: style.label,
          checked: _dockStyle == style,
          onSelected: () => _setDockStyle(style),
        ),
    ]);
  }

  void _showBoardMenu(BuildContext buttonContext) {
    _showMenuBelow(buttonContext, [
      const ContextMenuHeader('主页看板卡片'),
      for (final card in HomeBoardCardId.values)
        ContextMenuAction(
          icon: card.icon,
          label: card.label,
          checked: _enabledBoardCards.contains(card),
          onSelected: () => _toggleBoardCard(card),
        ),
      const ContextMenuDivider(),
      ContextMenuAction(
        icon: _editingBoard ? Icons.check_rounded : Icons.edit_rounded,
        label: _editingBoard ? '完成看板编辑' : '编辑主页看板',
        onSelected: _toggleEditBoard,
      ),
    ]);
  }

  void _showBackgroundMenu(BuildContext buttonContext) {
    _showMenuBelow(buttonContext, [
      const ContextMenuHeader('主页背景'),
      ContextMenuAction(
        icon: Icons.grid_4x4_rounded,
        label: '动态漂移网格',
        checked: HomeDriftingGrid.enabledNotifier.value,
        onSelected: _toggleGrid,
      ),
      const ContextMenuDivider(),
      const ContextMenuAction(
        icon: Icons.image_outlined,
        label: '自定义图片背景（即将支持）',
        enabled: false,
      ),
    ]);
  }

  /// 二级菜单：窄屏走底部菜单，桌面宽屏仍走锚点菜单
  void _showMenuBelow(
    BuildContext buttonContext,
    List<ContextMenuEntry> entries,
  ) {
    if (AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(buttonContext))) {
      unawaited(
        CuBottomSheetMenu.showFromContextEntries(
          buttonContext,
          entries: entries,
        ),
      );
      return;
    }
    ContextMenu.showBelow(context: buttonContext, entries: entries);
  }

  @override
  Widget build(BuildContext context) {
    final isPortrait = AppBreakpoints.isPortraitLayout(
      MediaQuery.sizeOf(context),
    );
    final isCurrent = ModalRoute.isCurrentOf(context) ?? true;
    _scheduleOverlayAvoidanceSync(isPortrait: isPortrait, isCurrent: isCurrent);

    return Padding(
      padding: EdgeInsets.all(
        isPortrait ? AppSpacing.group : AppSpacing.section,
      ),
      child: ValueListenableBuilder<Mindustry?>(
        valueListenable: config.versionOptions.selectedVersionNotifier,
        builder: (context, selectedVersion, _) {
          if (isPortrait) return _buildPortraitLayout(selectedVersion);
          return Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                right: _boardRightReserve,
                bottom: _boardBottomReserve,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: CuSingleChildScrollView(
                    clipBehavior: Clip.none,
                    showScrollbar: false,
                    fadeMask: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        HomeGuideStrip(
                          hasAnyVersion: _hasAnyVersion,
                          onOpenVersionSelect: _openVersionSelect,
                          onOpenAccount: _openAccountDrawer,
                          onStartEditBoard: () {
                            if (!_editingBoard) {
                              setState(() => _editingBoard = true);
                            }
                          },
                        ),
                        HomeBoard(
                          enabledCards: _enabledBoardCards,
                          cardSpans: _boardCardSpans,
                          selectedVersion: selectedVersion,
                          recentVersions: _recentVersions(),
                          onSelectVersion: _selectVersion,
                          onOpenVersionSelect: _openVersionSelect,
                          cloudCardBuilder: (span) => _HomeCloudStatusCard(
                            key: const ValueKey('home-cloud-status-card'),
                            selectedVersion: selectedVersion,
                            span: span,
                            onOpenVersionSelect: _openVersionSelect,
                            onOpenCloudSetting: _openVersionCloudSetting,
                          ),
                          editing: _editingBoard,
                          onReorder: _reorderBoardCard,
                          onToggleSpan: _toggleBoardCardSpan,
                          onRemoveCard: _toggleBoardCard,
                          onShowAddCardMenu: _showAddCardMenu,
                          onExitEdit: _toggleEditBoard,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                child: StageItem(
                  slot: 1,
                  offset: const Offset(0, -0.10),
                  exitOffset: const Offset(0, -0.14),
                  child: _buildCornerToolbar(),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: StageItem(
                  slot: 0,
                  offset: const Offset(0, 0.16),
                  exitOffset: const Offset(0, 0.20),
                  scale: 0.98,
                  child: HomeLaunchDock(
                    key: _desktopDockKey,
                    style: _dockStyle,
                    selectedVersion: selectedVersion,
                    hasAnyVersion: _hasAnyVersion,
                    recentVersionMenuBuilder: (_) => _buildRecentVersionMenu(),
                    onSelectVersionTap: _openVersionSelect,
                    onVersionSettingTap: _openVersionSetting,
                    onLaunchTap: _launchSelectedVersion,
                    launchState: _launchButtonState,
                    onSyncingSingleTap: _handleSyncingSingleTap,
                    onSyncingDoubleTap: _handleSyncingDoubleTap,
                    onStopRunningConfirm: _handleStopRunningConfirm,
                    onErrorTap: _handleErrorTap,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// 竖屏：标题行 + 铺满宽度的两列看板 + 底部通栏紧凑启动舱
  Widget _buildPortraitLayout(Mindustry? selectedVersion) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '画布看板',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium?.copyWith(color: colors.itemHint),
              ),
            ),
            _buildCompactToolbar(),
          ],
        ),
        const SizedBox(height: AppSpacing.related),
        Expanded(
          child: CuSingleChildScrollView(
            clipBehavior: Clip.none,
            showScrollbar: false,
            fadeMask: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HomeGuideStrip(
                  hasAnyVersion: _hasAnyVersion,
                  onOpenVersionSelect: _openVersionSelect,
                  onOpenAccount: _openAccountDrawer,
                  onStartEditBoard: () {
                    if (!_editingBoard) {
                      setState(() => _editingBoard = true);
                    }
                  },
                ),
                HomeBoard(
                  enabledCards: _enabledBoardCards,
                  cardSpans: _boardCardSpans,
                  selectedVersion: selectedVersion,
                  recentVersions: _recentVersions(),
                  onSelectVersion: _selectVersion,
                  onOpenVersionSelect: _openVersionSelect,
                  cloudCardBuilder: (span) => _HomeCloudStatusCard(
                    key: const ValueKey('home-cloud-status-card'),
                    selectedVersion: selectedVersion,
                    span: span,
                    onOpenVersionSelect: _openVersionSelect,
                    onOpenCloudSetting: _openVersionCloudSetting,
                  ),
                  editing: _editingBoard,
                  onReorder: _reorderBoardCard,
                  onToggleSpan: _toggleBoardCardSpan,
                  onRemoveCard: _toggleBoardCard,
                  onShowAddCardMenu: _showAddCardMenu,
                  onExitEdit: _toggleEditBoard,
                  fixedColumns: 2,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.group),
        ShellBottomNavAvoidance(
          child: StageItem(
            slot: 0,
            offset: const Offset(0, 0.16),
            exitOffset: const Offset(0, 0.20),
            scale: 0.98,
            child: HomeLaunchDock(
              style: _dockStyle,
              compact: true,
              selectedVersion: selectedVersion,
              hasAnyVersion: _hasAnyVersion,
              recentVersionMenuBuilder: (_) => _buildRecentVersionMenu(),
              onSelectVersionTap: _openVersionSelect,
              onVersionSettingTap: _openVersionSetting,
              onLaunchTap: _launchSelectedVersion,
              launchState: _launchButtonState,
              onSyncingSingleTap: _handleSyncingSingleTap,
              onSyncingDoubleTap: _handleSyncingDoubleTap,
              onStopRunningConfirm: _handleStopRunningConfirm,
              onErrorTap: _handleErrorTap,
            ),
          ),
        ),
      ],
    );
  }

  /// 竖屏轻量工具栏：折进标题行右侧，不再绝对定位盖住看板
  Widget _buildCompactToolbar() {
    return CuFrostedPanel(
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.itemShape,
      blur: AppBlur.subtle,
      padding: const EdgeInsets.all(AppSpacing.tight),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Builder(
            builder: (buttonContext) => _buildToolChip(
              icon: Icons.dashboard_customize_outlined,
              label: '看板',
              onTap: () => _showBoardMenu(buttonContext),
            ),
          ),
          _buildToolbarDivider(),
          Builder(
            builder: (buttonContext) => _buildToolChip(
              icon: Icons.wallpaper_outlined,
              label: '背景',
              onTap: () => _showBackgroundMenu(buttonContext),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCornerToolbar() {
    return CuFrostedPanel(
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.itemShape,
      blur: AppBlur.subtle,
      padding: const EdgeInsets.all(AppSpacing.tight),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Builder(
            builder: (buttonContext) => _buildToolChip(
              icon: Icons.dashboard_customize_outlined,
              label: '看板',
              onTap: () => _showBoardMenu(buttonContext),
            ),
          ),
          _buildToolbarDivider(),
          Builder(
            builder: (buttonContext) => _buildToolChip(
              icon: Icons.view_carousel_outlined,
              label: '布局',
              onTap: () => _showDockStyleMenu(buttonContext),
            ),
          ),
          _buildToolbarDivider(),
          Builder(
            builder: (buttonContext) => _buildToolChip(
              icon: Icons.wallpaper_outlined,
              label: '背景',
              onTap: () => _showBackgroundMenu(buttonContext),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbarDivider() {
    final colors = AppColors.of(context);
    return Container(
      width: AppBorderWidth.hairline,
      height: AppSpacing.group,
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.inline),
      color: colors.border,
    );
  }

  Widget _buildToolChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return CuPressable(
      onTap: onTap,
      borderRadius: AppRadius.controlShape,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.related,
        vertical: AppSpacing.tight,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.tight,
        children: [
          Icon(icon, size: AppIconSize.inline, color: colors.itemSecondary),
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
          ),
        ],
      ),
    );
  }
}

/// 主页「云存档状态」卡片：展示当前选中版本的云存档状态并提供直达入口 / 快捷同步
class _HomeCloudStatusCard extends StatefulWidget {
  const _HomeCloudStatusCard({
    super.key,
    required this.selectedVersion,
    required this.span,
    required this.onOpenVersionSelect,
    required this.onOpenCloudSetting,
  });

  final Mindustry? selectedVersion;
  final HomeBoardCardSpan span;
  final VoidCallback onOpenVersionSelect;
  final VoidCallback onOpenCloudSetting;

  @override
  State<_HomeCloudStatusCard> createState() => _HomeCloudStatusCardState();
}

class _HomeCloudStatusCardState extends State<_HomeCloudStatusCard> {
  CloudSyncOutcome? _outcome;
  bool _refreshing = false;
  int _requestEpoch = 0;
  CancelToken? _cancelToken;

  AccountManager get _accounts => AccountManager.instance;

  @override
  void initState() {
    super.initState();
    _accounts.snapshot.addListener(_onAccountChanged);
    _scheduleStatusRefresh();
  }

  @override
  void didUpdateWidget(covariant _HomeCloudStatusCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedVersion?.id != widget.selectedVersion?.id ||
        oldWidget.selectedVersion?.isolation !=
            widget.selectedVersion?.isolation) {
      _cancelInFlight();
      _outcome = null;
      _refreshing = false;
      _scheduleStatusRefresh();
    }
  }

  @override
  void dispose() {
    _cancelInFlight();
    _accounts.snapshot.removeListener(_onAccountChanged);
    super.dispose();
  }

  void _cancelInFlight() {
    _requestEpoch++;
    _cancelToken?.cancel('version changed or disposed');
    _cancelToken = null;
  }

  void _onAccountChanged() {
    if (!mounted) return;
    _cancelInFlight();
    setState(() {
      _outcome = null;
      _refreshing = false;
    });
    _scheduleStatusRefresh();
  }

  void _scheduleStatusRefresh() {
    final version = widget.selectedVersion;
    if (version == null ||
        !_accounts.isLoggedIn ||
        !CloudSaveService.globallyEnabled ||
        !CloudSaveService.isEnabled(version) ||
        CloudSaveService.isLocked(version)) {
      return;
    }
    final epoch = ++_requestEpoch;
    final tokenCancel = CancelToken();
    _cancelToken = tokenCancel;
    unawaited(_loadRemoteStatus(version, epoch, tokenCancel));
  }

  Future<void> _loadRemoteStatus(
    Mindustry version,
    int epoch,
    CancelToken cancelToken,
  ) async {
    if (mounted) {
      setState(() => _refreshing = true);
    }
    try {
      final accessToken = await _accounts.ensureAccessToken();
      if (accessToken == null || !mounted || epoch != _requestEpoch) return;
      final outcome = await CloudSaveService.syncStatus(
        accessToken: accessToken,
        version: version,
        cancelToken: cancelToken,
      );
      if (!mounted || epoch != _requestEpoch) return;
      setState(() => _outcome = outcome);
    } on Object {
      // 静默回退到本地快速态，不阻塞主页展示
    } finally {
      if (mounted && epoch == _requestEpoch) {
        setState(() => _refreshing = false);
      }
    }
  }

  Future<void> _triggerQuickUpload(Mindustry version) async {
    final token = await _accounts.ensureAccessToken();
    if (token == null) {
      if (mounted) {
        showToast(
          context: context,
          text: '请先登录社区账号',
          icon: Icons.info_outline,
          tone: CuNoticeTone.info,
        );
      }
      return;
    }
    final task = CloudSyncTask(
      direction: CloudSyncDirection.upload,
      versionTag: version.tag,
      idOverride: 'home_upload_${version.id}_${DateTime.now().millisecondsSinceEpoch}',
      onRun: (syncTask) async {
        final result = await CloudSaveService.upload(
          accessToken: token,
          version: version,
          reason: CloudSaveUploadReason.manual,
          onSendProgress: (sent, total) {
            if (total > 0) syncTask.progress = sent / total;
          },
        );
        final snap = result.snapshot;
        final revText = snap?.revision != null
            ? '第 ${snap!.revision} 版'
            : '最新快照';
        return '已上传$revText（${formatBytes(snap?.size ?? result.archiveBytes)}）';
      },
    );
    task.cancelWhenLoggedOut();
    addTask(task);
    await task.done;
    if (!mounted) return;
    if (task.error == null) {
      showFeedbackNotice(
        context: context,
        icon: Icons.cloud_upload_outlined,
        title: '云存档上传完成',
        content: task.result ?? '',
        tone: CuNoticeTone.success,
      );
      _scheduleStatusRefresh();
    } else {
      showFeedbackNotice(
        context: context,
        icon: Icons.error_outline,
        title: '云存档上传失败',
        content: removeNewlines('${task.error}'),
        tone: CuNoticeTone.danger,
      );
    }
  }

  ({
    String statusLabel,
    Color? statusColor,
    String? trailingText,
    String summary,
    String actionLabel,
    CuButtonKind actionKind,
    IconData actionIcon,
    VoidCallback? onAction,
  })
  _resolveView(BuildContext context, Mindustry? version) {
    final colors = AppColors.of(context);
    if (version == null) {
      return (
        statusLabel: '未选版本',
        statusColor: null,
        trailingText: null,
        summary: '选择一个游戏版本后查看云存档状态',
        actionLabel: '选择版本',
        actionKind: CuButtonKind.plain,
        actionIcon: Icons.apps_rounded,
        onAction: widget.onOpenVersionSelect,
      );
    }
    if (!_accounts.isLoggedIn) {
      return (
        statusLabel: '未登录',
        statusColor: null,
        trailingText: null,
        summary: '登录后可自动同步「${version.tag}」的存档',
        actionLabel: '去设置',
        actionKind: CuButtonKind.plain,
        actionIcon: Icons.tune_rounded,
        onAction: widget.onOpenCloudSetting,
      );
    }
    if (CloudSaveService.isLocked(version)) {
      return (
        statusLabel: '归属其他账号',
        statusColor: colors.warning,
        trailingText: '已锁定',
        summary: '当前数据目录归属其他账号，需先接管归属',
        actionLabel: '去设置',
        actionKind: CuButtonKind.plain,
        actionIcon: Icons.tune_rounded,
        onAction: widget.onOpenCloudSetting,
      );
    }
    if (!CloudSaveService.globallyEnabled ||
        !CloudSaveService.isEnabled(version)) {
      return (
        statusLabel: '未开启',
        statusColor: null,
        trailingText: null,
        summary: !CloudSaveService.globallyEnabled
            ? '全局云存档总开关已关闭'
            : '当前版本未开启云存档',
        actionLabel: '去设置',
        actionKind: CuButtonKind.plain,
        actionIcon: Icons.tune_rounded,
        onAction: widget.onOpenCloudSetting,
      );
    }

    final outcome = _outcome;
    if (outcome != null) {
      switch (outcome.status) {
        case CloudSyncStatus.conflicted:
          final remoteAt = outcome.remote?.createdAt;
          return (
            statusLabel: '存在冲突',
            statusColor: colors.error,
            trailingText: remoteAt == null
                ? null
                : timeSince(remoteAt.toLocal()),
            summary: '本机与云端均有新进度，请对比处理',
            actionLabel: '去处理',
            actionKind: CuButtonKind.solid,
            actionIcon: Icons.compare_arrows_rounded,
            onAction: widget.onOpenCloudSetting,
          );
        case CloudSyncStatus.pendingUpload:
          final count = outcome.changedFiles.length;
          final savedAt = outcome.local.savedAt;
          return (
            statusLabel: '待上传',
            statusColor: colors.warning,
            trailingText: savedAt == null
                ? null
                : timeSince(savedAt.toLocal()),
            summary: count > 0 ? '本机有 $count 处新进度待上传' : '本机有新进度待上传',
            actionLabel: '立即上传',
            actionKind: CuButtonKind.solid,
            actionIcon: Icons.cloud_upload_outlined,
            onAction: () => unawaited(_triggerQuickUpload(version)),
          );
        case CloudSyncStatus.pendingDownload:
          final rev = outcome.remote?.revision;
          final remoteAt = outcome.remote?.createdAt;
          return (
            statusLabel: '云端有更新',
            statusColor: colors.accentText,
            trailingText: remoteAt != null
                ? timeSince(remoteAt.toLocal())
                : (rev != null ? '第 $rev 版' : null),
            summary: rev != null ? '云端有第 $rev 版新进度' : '云端有更新进度可同步',
            actionLabel: '去管理',
            actionKind: CuButtonKind.solid,
            actionIcon: Icons.cloud_download_outlined,
            onAction: widget.onOpenCloudSetting,
          );
        case CloudSyncStatus.upToDate:
          final syncedAt = outcome.remote?.createdAt;
          final timeText = syncedAt == null
              ? null
              : timeSince(syncedAt.toLocal());
          return (
            statusLabel: '已同步',
            statusColor: null,
            trailingText: timeText,
            summary: '本机与云端已同步',
            actionLabel: '去管理',
            actionKind: CuButtonKind.plain,
            actionIcon: Icons.tune_rounded,
            onAction: widget.onOpenCloudSetting,
          );
        case CloudSyncStatus.boundUnsynced:
          return (
            statusLabel: '待首次同步',
            statusColor: colors.warning,
            trailingText: '已关联',
            summary: '已关联云端存档，请选择首次同步方向',
            actionLabel: '去设置',
            actionKind: CuButtonKind.solid,
            actionIcon: Icons.tune_rounded,
            onAction: widget.onOpenCloudSetting,
          );
        case CloudSyncStatus.noSlot:
          final isDefault = CloudSaveService.profileIdOf(version) == 'default';
          return (
            statusLabel: isDefault ? '默认存档' : '未关联',
            statusColor: null,
            trailingText: null,
            summary: isDefault ? '使用未隔离默认存档，尚未上传' : '当前版本尚未关联云端存档',
            actionLabel: '去设置',
            actionKind: CuButtonKind.plain,
            actionIcon: Icons.tune_rounded,
            onAction: widget.onOpenCloudSetting,
          );
      }
    }

    // 内存/本地快速态兜底（首帧不卡顿）
    final localState = CloudSaveService.localState(version);
    final isDefault = CloudSaveService.profileIdOf(version) == 'default';
    if (localState != null && localState.hasBaseline) {
      if (localState.stale) {
        return (
          statusLabel: '关联失效',
          statusColor: colors.warning,
          trailingText: null,
          summary: '关联的云端存档已不存在',
          actionLabel: '去设置',
          actionKind: CuButtonKind.solid,
          actionIcon: Icons.tune_rounded,
          onAction: widget.onOpenCloudSetting,
        );
      }
      final slotLabel = localState.slotName;
      return (
        statusLabel: _refreshing ? '检查中' : '已同步',
        statusColor: null,
        trailingText: _refreshing ? '同步中' : null,
        summary: slotLabel != null && slotLabel.isNotEmpty
            ? slotLabel
            : '已关联云端存档',
        actionLabel: '去管理',
        actionKind: CuButtonKind.plain,
        actionIcon: Icons.tune_rounded,
        onAction: widget.onOpenCloudSetting,
      );
    }
    if (localState != null) {
      return (
        statusLabel: '待首次同步',
        statusColor: colors.warning,
        trailingText: '已关联',
        summary: '已关联云端，待首次同步',
        actionLabel: '去设置',
        actionKind: CuButtonKind.plain,
        actionIcon: Icons.tune_rounded,
        onAction: widget.onOpenCloudSetting,
      );
    }
    return (
      statusLabel: isDefault ? '默认存档' : (_refreshing ? '检查中' : '未关联'),
      statusColor: null,
      trailingText: _refreshing ? '同步中' : null,
      summary: isDefault ? '使用未隔离默认存档' : '尚未关联云端存档',
      actionLabel: '去设置',
      actionKind: CuButtonKind.plain,
      actionIcon: Icons.tune_rounded,
      onAction: widget.onOpenCloudSetting,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final view = _resolveView(context, widget.selectedVersion);
    final isWide = widget.span == HomeBoardCardSpan.wide;

    final trailing = view.trailingText == null
        ? null
        : Text(
            view.trailingText!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
          );

    final statusText = Text(
      view.statusLabel,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: textTheme.headlineLarge?.copyWith(
        color: view.statusColor ?? colors.itemPrimary,
        height: 1.0,
      ),
    );

    if (!isWide) {
      return HomeBoardCardTemplate(
        icon: HomeBoardCardId.cloudSync.icon,
        title: '云存档',
        trailing: trailing,
        onTap: view.onAction,
        body: statusText,
        footer: view.summary,
      );
    }

    return HomeBoardCardTemplate(
      icon: HomeBoardCardId.cloudSync.icon,
      title: '云存档',
      trailing: trailing,
      body: Row(
        spacing: AppSpacing.related,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.tight,
              children: [
                statusText,
                Text(
                  view.summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
                ),
              ],
            ),
          ),
          CuButton(
            label: view.actionLabel,
            icon: view.actionIcon,
            kind: view.actionKind,
            size: CuButtonSize.compact,
            onTap: view.onAction,
          ),
        ],
      ),
    );
  }
}
