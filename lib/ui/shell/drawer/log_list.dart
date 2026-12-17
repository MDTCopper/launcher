import 'package:copper_launcher/domain/task_log.dart';
import 'dart:io';

import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/tile/cu_log_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/scroll/lazy_column.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:copper_launcher/ui/theme/cu_icons.dart';

export 'package:copper_launcher/domain/task_log.dart';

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
    showToast(text: AppLocalizations.of(context).logCopiedSingle, tone: CuNoticeTone.success, context: context);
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

  Future<void> _exportLogs(List<LogEntry> entries) async {
    if (entries.isEmpty) return;
    final location = await getSaveLocation(
      suggestedName: 'copper_logs.txt',
      acceptedTypeGroups: [
        XTypeGroup(label: AppLocalizations.of(context).logExportFileType, extensions: ['txt', 'log']),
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

    final filters = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: AppSpacing.tight + 2,
        children: [
          CuChip(
            label: AppLocalizations.of(context).commonAll,
            selected: _selectedType == null,
            onTap: () => setState(() => _selectedType = null),
          ),
          CuChip(
            label: AppLocalizations.of(context).logLevelInfo,
            selected: _selectedType == LogType.info,
            onTap: () => setState(() => _selectedType = LogType.info),
          ),
          CuChip(
            label: AppLocalizations.of(context).logLevelSuccess,
            selected: _selectedType == LogType.success,
            onTap: () => setState(() => _selectedType = LogType.success),
          ),
          CuChip(
            label: AppLocalizations.of(context).logLevelWarning,
            selected: _selectedType == LogType.warning,
            onTap: () => setState(() => _selectedType = LogType.warning),
          ),
          CuChip(
            label: AppLocalizations.of(context).logLevelError,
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
          icon: Icons.filter_list_off_outlined,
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
                  : CuSingleChildScrollView(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.group,
                        AppSpacing.tight,
                        AppSpacing.group,
                        AppSpacing.section,
                      ),
                      child: CuLazyColumn(
                        itemCount: filtered.length,
                        estimatedItemExtent: 72,
                        cacheKey: filtered.length,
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
            ),
          ],
        );
      },
    );
  }
}

