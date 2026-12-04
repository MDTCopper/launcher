import 'dart:io';

import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_log_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

void addTaskLog(LogEntry entry) => TaskLogManager.addLog(entry);

/// 日志管理：全局共享，[logNotifier] 供列表监听
///
/// 上限 [_kMaxLogs]：99
class TaskLogManager {
  static final _instance = TaskLogManager._();
  const TaskLogManager._();
  factory TaskLogManager() => _instance;

  /// 日志条数上限
  static const int _kMaxLogs = 99;

  static final ValueNotifier<List<LogEntry>> logNotifier = ValueNotifier([]);

  static List<LogEntry> get logList => logNotifier.value;

  static void addLog(LogEntry entry) {
    final current = logNotifier.value;
    if (current.length >= _kMaxLogs) {
      logNotifier.value = List.of(current.skip(1))..add(entry);
      return;
    }
    logNotifier.value = List.of(current)..add(entry);
  }

  static void removeAll() {
    logNotifier.value = [];
  }
}

class TaskLogList extends StatefulWidget {
  const TaskLogList({super.key});
  @override
  State<StatefulWidget> createState() => _TaskLogListState();
}

class _TaskLogListState extends State<TaskLogList> {
  static final DateFormat _timeFormat = DateFormat('HH:mm:ss');

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  String _query = '';
  LogType? _selectedType;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final next = _searchController.text.trim();
    if (next == _query) return;
    setState(() => _query = next);
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _selectedType = null;
    });
  }

  List<LogEntry> _filterEntries(List<LogEntry> entries) {
    final lowerQuery = _query.toLowerCase();
    final filtered = <LogEntry>[];
    for (var i = entries.length - 1; i >= 0; i--) {
      final entry = entries[i];
      if (_selectedType != null && entry.type != _selectedType) continue;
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
    showToast(text: '已复制日志', tone: CuNoticeTone.success, context: context);
  }

  Future<void> _copyLogs(List<LogEntry> entries) async {
    if (entries.isEmpty) return;
    final content = entries.map(_formatEntryText).join('\n');
    await Clipboard.setData(ClipboardData(text: content));
    if (!mounted) return;
    showToast(
      text: '已复制 ${entries.length} 条日志',
      tone: CuNoticeTone.success,
      context: context,
    );
  }

  Future<void> _exportLogs(List<LogEntry> entries) async {
    if (entries.isEmpty) return;
    final location = await getSaveLocation(
      suggestedName: 'copper_logs.txt',
      acceptedTypeGroups: const [
        XTypeGroup(label: '文本文件', extensions: ['txt', 'log']),
      ],
    );
    if (location == null) return;
    final content = entries.map(_formatEntryText).join('\n');
    await File(location.path).writeAsString(content);
    if (!mounted) return;
    showToast(
      text: '日志已导出',
      tone: CuNoticeTone.success,
      context: context,
    );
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
      hint: '搜索日志...',
      prefix: Icon(Icons.search_rounded, size: 16, color: colors.itemHint),
      suffix: _query.isNotEmpty
          ? Icon(Icons.close_rounded, size: 16, color: colors.itemHint)
          : null,
      onSuffixTap: _query.isNotEmpty ? _searchController.clear : null,
    );

    final actions = <Widget>[
      CuIconButton(
        icon: Icons.copy_all_outlined,
        hint: '复制日志',
        size: 32,
        iconSize: 16,
        enabled: filtered.isNotEmpty,
        onTap: () => _copyLogs(filtered),
      ),
      CuIconButton(
        icon: Icons.download_outlined,
        hint: '导出日志',
        size: 32,
        iconSize: 16,
        enabled: filtered.isNotEmpty,
        onTap: () => _exportLogs(filtered),
      ),
      CuIconButton(
        icon: Icons.delete_outline_rounded,
        hint: '清空日志',
        size: 32,
        iconSize: 16,
        enabled: allEntries.isNotEmpty,
        onTap: TaskLogManager.removeAll,
      ),
    ];

    final filters = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: AppSpacing.tight + 2,
        children: [
          CuChip(
            label: '全部',
            selected: _selectedType == null,
            onTap: () => setState(() => _selectedType = null),
          ),
          CuChip(
            label: '信息',
            selected: _selectedType == LogType.info,
            onTap: () => setState(() => _selectedType = LogType.info),
          ),
          CuChip(
            label: '成功',
            selected: _selectedType == LogType.success,
            onTap: () => setState(() => _selectedType = LogType.success),
          ),
          CuChip(
            label: '警告',
            selected: _selectedType == LogType.warning,
            onTap: () => setState(() => _selectedType = LogType.warning),
          ),
          CuChip(
            label: '错误',
            selected: _selectedType == LogType.error,
            onTap: () => setState(() => _selectedType = LogType.error),
          ),
        ],
      ),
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
      return const Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(AppSpacing.block),
          child: CuEmptyState(
            icon: Icons.article_outlined,
            title: '暂无运行日志',
            message: '启动游戏、下载资源或执行任务时将在此记录日志',
          ),
        ),
      );
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.block),
        child: CuEmptyState(
          icon: Icons.filter_list_off_outlined,
          title: '没有匹配的日志',
          message: '尝试调整搜索关键词或日志级别筛选',
          action: CuButton(
            label: '重置筛选',
            icon: Icons.refresh_rounded,
            kind: CuButtonKind.plain,
            onTap: _resetFilters,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<LogEntry>>(
      valueListenable: TaskLogManager.logNotifier,
      builder: (context, allEntries, _) {
        final filtered = _filterEntries(allEntries);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (allEntries.isNotEmpty)
              StageItem(
                slot: 0,
                transitionBuilder: StageTransitions.depthSlide(distance: 14),
                child: _buildToolbar(context, allEntries, filtered),
              ),
            Expanded(
              child: filtered.isEmpty
                  ? StageItem(
                      slot: 0,
                      transitionBuilder: StageTransitions.depthSlide(
                        distance: 18,
                      ),
                      child: _buildEmptyState(
                        hasAnyLogs: allEntries.isNotEmpty,
                      ),
                    )
                  : CuListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.group,
                        AppSpacing.tight,
                        AppSpacing.group,
                        AppSpacing.section,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final entry = filtered[index];
                        final animateSlot = index < 8;
                        return StageItem(
                          key: ValueKey(entry),
                          slot: animateSlot ? index + 1 : null,
                          animate: animateSlot,
                          transitionBuilder: StageTransitions.depthSlide(
                            distance: 20,
                          ),
                          child: _buildLogCard(context, entry),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

enum LogType { info, success, error, warning }

class LogEntry {
  final LogType type;
  final String describe;
  final DateTime time;

  /// 等宽详情（堆栈 / 命令输出），给了就能在日志条目里展开查看
  final String? detail;

  /// 0~1 的过程进度（下载 / 解压），给了就显示进度条
  final double? progress;

  /// 正文用等宽字体
  final bool mono;

  LogEntry(
    this.type,
    this.describe, {
    this.detail,
    this.progress,
    this.mono = false,
  }) : time = DateTime.now();
}
