import 'dart:io';

import 'package:copper_launcher/domain/task_log.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_checkbox.dart';
import 'package:copper_launcher/ui/components/selection/multi_check_group.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/tile/cu_log_tile.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/components/file_drag_out_detector.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/file_drag_out.dart';
import 'package:copper_launcher/util/share_out.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

export 'package:copper_launcher/domain/task_log.dart';

class TaskLogList extends StatefulWidget {
  const TaskLogList({super.key});
  @override
  State<StatefulWidget> createState() => _TaskLogListState();
}

class _TaskLogListState extends State<TaskLogList> {
  static final DateFormat _timeFormat = DateFormat('HH:mm:ss');
  static const Duration _insertDuration = Duration(milliseconds: 220);
  static const Duration _removeDuration = Duration(milliseconds: 190);

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey<AnimatedListState> _listKey = GlobalKey<AnimatedListState>();

  final List<LogEntry> _displayed = <LogEntry>[];
  String _query = '';
  final Set<LogType> _selectedTypes = <LogType>{};

  @override
  void initState() {
    super.initState();
    _displayed.addAll(_filterEntries(TaskLogManager.logNotifier.value));
    _searchController.addListener(_onSearchChanged);
    TaskLogManager.logNotifier.addListener(_onLogsChanged);
  }

  @override
  void dispose() {
    TaskLogManager.logNotifier.removeListener(_onLogsChanged);
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onLogsChanged() {
    if (!mounted) return;
    _syncDisplayed();
  }

  void _onSearchChanged() {
    final next = _searchController.text.trim();
    if (next == _query) return;
    _query = next;
    _syncDisplayed();
  }

  void _setTypes(Set<LogType?> next) {
    final tappedAll = next.contains(null) && _selectedTypes.isNotEmpty;
    _selectedTypes.clear();
    if (!tappedAll) {
      _selectedTypes.addAll(next.whereType<LogType>());
      if (_selectedTypes.length == LogType.values.length) {
        _selectedTypes.clear();
      }
    }
    _syncDisplayed();
  }

  void _resetFilters() {
    _searchController.clear();
    _query = '';
    _selectedTypes.clear();
    _syncDisplayed();
  }

  void _syncDisplayed() {
    final next = _filterEntries(TaskLogManager.logNotifier.value);
    final listState = _listKey.currentState;
    final disableAnimations =
        mounted && MediaQuery.disableAnimationsOf(context);
    final insertDur = disableAnimations ? Duration.zero : _insertDuration;
    final removeDur = disableAnimations ? Duration.zero : _removeDuration;

    if (listState == null) {
      _displayed
        ..clear()
        ..addAll(next);
      if (mounted) setState(() {});
      return;
    }

    final nextSet = Set<LogEntry>.identity()..addAll(next);

    // 1. 从后往前移除不再满足条件的条目，播放收起淡出动画
    for (var i = _displayed.length - 1; i >= 0; i--) {
      if (!nextSet.contains(_displayed[i])) {
        final removed = _displayed.removeAt(i);
        listState.removeItem(
          i,
          (context, animation) =>
              _buildAnimatedItem(context, removed, animation, removing: true),
          duration: removeDur,
        );
      }
    }

    // 2. 从前往后插入新增条目，播放展开滑入动画
    for (var i = 0; i < next.length; i++) {
      final target = next[i];
      if (i >= _displayed.length || !identical(_displayed[i], target)) {
        final existingIdx = _displayed.indexWhere((e) => identical(e, target));
        if (existingIdx != -1) {
          final moved = _displayed.removeAt(existingIdx);
          listState.removeItem(
            existingIdx,
            (context, animation) =>
                _buildAnimatedItem(context, moved, animation, removing: true),
            duration: Duration.zero,
          );
        }
        _displayed.insert(i, target);
        listState.insertItem(i, duration: insertDur);
      }
    }

    if (mounted) setState(() {});
  }

  List<LogEntry> _filterEntries(List<LogEntry> entries) {
    final lowerQuery = _query.toLowerCase();
    final filtered = <LogEntry>[];
    for (var i = entries.length - 1; i >= 0; i--) {
      final entry = entries[i];
      if (_selectedTypes.isNotEmpty && !_selectedTypes.contains(entry.type)) continue;
      if (lowerQuery.isNotEmpty) {
        final inDescribe = entry.describe.toLowerCase().contains(lowerQuery);
        final inDetail =
            entry.detail?.toLowerCase().contains(lowerQuery) ?? false;
        if (!inDescribe && !inDetail) continue;
      }
      filtered.add(entry);
    }
    return filtered;
  }

  String _formatEntryText(LogEntry entry) {
    final time = _timeFormat.format(entry.time);
    final levelTag = switch (entry.type) {
      LogType.info => 'INFO',
      LogType.success => 'SUCCESS',
      LogType.warning => 'WARN',
      LogType.error => 'ERROR',
    };
    final base = '[$time] [$levelTag] ${entry.describe}';
    if (entry.detail == null || entry.detail!.isEmpty) return base;
    return '$base\n${entry.detail}';
  }

  Future<void> _copyEntry(LogEntry entry) async {
    await Clipboard.setData(ClipboardData(text: _formatEntryText(entry)));
    if (!mounted) return;
    showToast(
      text: AppLocalizations.of(context).logCopiedSingle,
      tone: CuNoticeTone.success,
      context: context,
    );
  }

  Future<void> _copyLogs(List<LogEntry> entries) async {
    if (entries.isEmpty) return;
    final content = entries.map(_formatEntryText).join('\n');
    await Clipboard.setData(ClipboardData(text: content));
    if (!mounted) return;
    showToast(
      text: AppLocalizations.of(context).logCopiedCount(entries.length),
      tone: CuNoticeTone.success,
      context: context,
    );
  }

  File _writeTempLogsFile(List<LogEntry> entries) {
    final content = entries.map(_formatEntryText).join('\n');
    final file = File('${Directory.systemTemp.path}${Platform.pathSeparator}copper_logs.txt');
    file.writeAsStringSync(content);
    return file;
  }

  Future<void> _dragLogs(List<LogEntry> entries, Offset globalPosition) async {
    if (!FileDragOut.isSupported || entries.isEmpty) return;
    final file = _writeTempLogsFile(entries);
    await FileDragOut.start([file.path], globalPosition: globalPosition);
  }

  Future<void> _shareLogs(List<LogEntry> entries) async {
    if (entries.isEmpty) return;
    if (!Platform.isAndroid) {
      await _exportLogs(entries);
      return;
    }
    final file = _writeTempLogsFile(entries);
    await ShareOut.shareFiles(
      [file.path],
      title: AppLocalizations.of(context).launcherSettingShareLogTitle,
      text: AppLocalizations.of(context).launcherSettingShareLogText,
    );
  }

  Future<void> _exportLogs(List<LogEntry> entries) async {
    if (entries.isEmpty) return;
    try {
      final location = await getSaveLocation(
        suggestedName: 'copper_logs.txt',
        acceptedTypeGroups: [
          XTypeGroup(
            label: AppLocalizations.of(context).logExportFileType,
            extensions: ['txt', 'log'],
          ),
        ],
      );
      if (location == null) return;
      final content = entries.map(_formatEntryText).join('\n');
      await File(location.path).writeAsString(content);
      if (!mounted) return;
      showToast(
        text: AppLocalizations.of(context).logExported,
        tone: CuNoticeTone.success,
        context: context,
      );
    } catch (error) {
      if (!mounted) return;
      showToast(
        text: '$error',
        tone: CuNoticeTone.danger,
        context: context,
      );
    }
  }

  CuLogLevel _level(LogType type) => switch (type) {
    LogType.info => CuLogLevel.info,
    LogType.success => CuLogLevel.success,
    LogType.error => CuLogLevel.error,
    LogType.warning => CuLogLevel.warning,
  };

  Widget _buildToolbar(
    BuildContext context,
    List<LogEntry> allEntries,
    List<LogEntry> filtered,
  ) {
    final colors = AppColors.of(context);

    final searchField = CuTextField(
      controller: _searchController,
      height: 34,
      hint: AppLocalizations.of(context).logSearchHint,
      prefix: Icon(CuIcons.search, size: 16, color: colors.itemHint),
      suffix: _query.isNotEmpty
          ? Icon(CuIcons.close, size: 16, color: colors.itemHint)
          : null,
      onSuffixTap: _query.isNotEmpty ? _searchController.clear : null,
    );

    final actions = <Widget>[
      CuIconButton(
        icon: CuIcons.copy,
        hint: AppLocalizations.of(context).logCopyHint,
        size: 32,
        iconSize: 16,
        enabled: filtered.isNotEmpty,
        onTap: () => _copyLogs(filtered),
      ),
      FileDragOutDetector(
        enabled: FileDragOut.isSupported && filtered.isNotEmpty,
        onDragStart: (pos) => _dragLogs(filtered, pos),
        child: CuIconButton(
          icon: CuIcons.share,
          hint: AppLocalizations.of(context).settingLogShare,
          size: 32,
          iconSize: 16,
          enabled: filtered.isNotEmpty,
          onTap: () => _shareLogs(filtered),
        ),
      ),
      if (!Platform.isAndroid && !Platform.isIOS)
        CuIconButton(
          icon: CuIcons.download,
          hint: AppLocalizations.of(context).logExportHint,
          size: 32,
          iconSize: 16,
          enabled: filtered.isNotEmpty,
          onTap: () => _exportLogs(filtered),
        ),
      CuIconButton(
        icon: CuIcons.trash,
        hint: AppLocalizations.of(context).logClearHint,
        size: 32,
        iconSize: 16,
        enabled: allEntries.isNotEmpty,
        onTap: TaskLogManager.removeAll,
      ),
    ];

    final l10n = AppLocalizations.of(context);
    final filters = MultiCheckGroup<LogType?>(
      size: CuCheckboxSize.compact,
      spacing: AppSpacing.tight,
      runSpacing: AppSpacing.tight,
      selectedValues: _selectedTypes.isEmpty
          ? const <LogType?>{null}
          : _selectedTypes.cast<LogType?>(),
      onChanged: _setTypes,
      options: [
        MultiCheckOption<LogType?>(value: null, label: l10n.commonAll),
        MultiCheckOption<LogType?>(
          value: LogType.info,
          label: l10n.logLevelInfo,
        ),
        MultiCheckOption<LogType?>(
          value: LogType.success,
          label: l10n.logLevelSuccess,
        ),
        MultiCheckOption<LogType?>(
          value: LogType.warning,
          label: l10n.logLevelWarning,
        ),
        MultiCheckOption<LogType?>(
          value: LogType.error,
          label: l10n.logLevelError,
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.group,
        AppSpacing.related,
        AppSpacing.group,
        AppSpacing.related,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(child: searchField),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpacing.tight,
                children: actions,
              ),
            ],
          ),
          filters,
        ],
      ),
    );
  }

  Widget _buildAnimatedItem(
    BuildContext context,
    LogEntry entry,
    Animation<double> animation, {
    bool removing = false,
  }) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: removing ? Curves.easeInCubic : Curves.easeOutCubic,
    );
    return SizeTransition(
      sizeFactor: curved,
      axisAlignment: -1.0,
      child: FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: Offset(0, removing ? -0.06 : -0.10),
            end: Offset.zero,
          ).animate(curved),
          child: _buildLogCard(context, entry),
        ),
      ),
    );
  }

  Widget _buildLogCard(BuildContext context, LogEntry entry) {
    final colors = AppColors.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.related),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: AnimatedSize(
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: CuLogTile(
          text: entry.describe,
          level: _level(entry.type),
          time: _timeFormat.format(entry.time),
          detail: entry.detail,
          progress: entry.progress,
          mono: entry.mono,
          onCopy: () => _copyEntry(entry),
        ),
      ),
    );
  }

  Widget _buildEmptyState({required bool hasAnyLogs}) {
    if (!hasAnyLogs) {
      return Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(AppSpacing.block),
          child: CuEmptyState(
            icon: CuIcons.article,
            title: AppLocalizations.of(context).logEmptyTitle,
            message: AppLocalizations.of(context).logEmptyMessage,
          ),
        ),
      );
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.block),
        child: CuEmptyState(
          icon: CuIcons.filterOff,
          title: AppLocalizations.of(context).logNoMatchTitle,
          message: AppLocalizations.of(context).logNoMatchMessage,
          action: CuButton(
            label: AppLocalizations.of(context).logResetFilters,
            icon: CuIcons.refresh,
            kind: CuButtonKind.plain,
            onTap: _resetFilters,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allEntries = TaskLogManager.logNotifier.value;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (allEntries.isNotEmpty)
          StageItem(
            slot: 0,
            transitionBuilder: StageTransitions.depthSlide(distance: 14),
            child: _buildToolbar(context, allEntries, _displayed),
          ),
        Expanded(
          child: Stack(
            children: [
              AnimatedList(
                key: _listKey,
                controller: _scrollController,
                initialItemCount: _displayed.length,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.group,
                  AppSpacing.tight,
                  AppSpacing.group,
                  AppSpacing.section,
                ),
                itemBuilder: (context, index, animation) {
                  if (index >= _displayed.length) {
                    return const SizedBox.shrink();
                  }
                  final entry = _displayed[index];
                  return StageItem(
                    key: ValueKey(entry),
                    slot: index < 10 ? index + 1 : 10,
                    animate: true,
                    transitionBuilder: StageTransitions.depthSlide(
                      distance: 20,
                    ),
                    child: _buildAnimatedItem(context, entry, animation),
                  );
                },
              ),
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: _displayed.isNotEmpty,
                  child: AnimatedOpacity(
                    opacity: _displayed.isEmpty ? 1.0 : 0.0,
                    duration: disableAnimations
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: StageItem(
                      slot: 0,
                      transitionBuilder: StageTransitions.depthSlide(
                        distance: 18,
                      ),
                      child: _buildEmptyState(
                        hasAnyLogs: allEntries.isNotEmpty,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
