import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
import 'package:copper_launcher/ui/components/core/cu_slider.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/version/memory_usage.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/util/auto_memory.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/format/ram_rank_list.dart';
import 'package:copper_launcher/util/system_info.dart';
import 'package:flutter/material.dart';

/// 共享的游戏内存分配设置卡片（桌面端独立成卡）
class JvmMemorySettingCard extends StatelessWidget {
  const JvmMemorySettingCard({
    super.key,
    required this.enterKey,
    required this.order,
    required this.enterEpoch,
    this.onRamRead,
  });

  final String enterKey;
  final int order;
  final int enterEpoch;
  final VoidCallback? onRamRead;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return VersionSettingCard(
      enterKey: enterKey,
      order: order,
      enterEpoch: enterEpoch,
      title: l10n.launchSettingMemoryTitle,
      subtitle: Platform.isAndroid
          ? l10n.launchSettingMemorySubtitleAndroid
          : l10n.launchSettingMemorySubtitle,
      showDividers: false,
      children: [JvmMemorySettingRows(onRamRead: onRamRead)],
    );
  }
}

/// 游戏内存分配设置行组（可嵌入「常规启动」卡或独立成卡）
class JvmMemorySettingRows extends StatefulWidget {
  const JvmMemorySettingRows({super.key, this.onRamRead});

  final VoidCallback? onRamRead;

  @override
  State<JvmMemorySettingRows> createState() => _JvmMemorySettingRowsState();
}

class _JvmMemorySettingRowsState extends State<JvmMemorySettingRows> {
  static Memory _freeMemory = Memory(gb: 12);
  static Memory _totalMemory = Memory(gb: 16);

  int _autoModTotalBytes = 0;
  Memory _autoMemoryEstimate = const Memory(gb: 1);
  Timer? _getMemoryTimer;

  LaunchOptions get _launchOptions => config.setting.launchOptions;
  Memory get _memory => _launchOptions.memory;
  bool get _autoMemory => _launchOptions.autoMemory;
  Memory get _displayedMemory => _autoMemory ? _autoMemoryEstimate : _memory;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _getRam();
    });
  }

  @override
  void dispose() {
    _getMemoryTimer?.cancel();
    super.dispose();
  }

  Future<void> _getRam() async {
    widget.onRamRead?.call();
    final snapshot = await SysInfo.getMemorySnapshot();
    if (!mounted) return;
    _totalMemory = Memory(bytes: snapshot.totalBytes);
    _freeMemory = Memory(bytes: snapshot.freeBytes);
    _autoMemoryEstimate = AutoMemory.estimate(
      availableBytes: snapshot.usableBytes,
      enabledModTotalBytes: _autoModTotalBytes,
    );
    setState(() {});

    unawaited(() async {
      await _loadAutoModTotal();
      if (!mounted) return;
      _autoMemoryEstimate = AutoMemory.estimate(
        availableBytes: snapshot.usableBytes,
        enabledModTotalBytes: _autoModTotalBytes,
      );
      setState(() {});
    }());

    _getMemoryTimer?.cancel();
    _getMemoryTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      final next = await SysInfo.getMemorySnapshot();
      if (!mounted) return;
      _totalMemory = Memory(bytes: next.totalBytes);
      _freeMemory = Memory(bytes: next.freeBytes);
      _autoMemoryEstimate = AutoMemory.estimate(
        availableBytes: next.usableBytes,
        enabledModTotalBytes: _autoModTotalBytes,
      );
      setState(() {});
    });
  }

  Future<void> _loadAutoModTotal() async {
    final version = config.versionOptions.selectedVersion;
    _autoModTotalBytes = version == null
        ? 0
        : await sumEnabledModSizesIn(
            version.modsPaths,
            settingsPath: version.settingPath,
          );
  }

  int _memoryDivisions() {
    final limit =
        memoryRankList.indexWhere((element) => element >= _totalMemory.inGB) -
        1;
    if (limit < 0) return memoryRankList.length - 1;
    return limit.clamp(1, memoryRankList.length - 1);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final divisions = _memoryDivisions();
    final currentRank = memoryRankList.indexWhere(
      (element) => element >= _memory.inGB,
    );
    final rankIndex = currentRank < 0
        ? divisions
        : currentRank.clamp(0, divisions);
    final memoryValue = rankIndex / divisions;
    final selectedGB = memoryRankList[rankIndex];
    final valueLabel = selectedGB == selectedGB.roundToDouble()
        ? '${selectedGB.round()} GB'
        : '${selectedGB.toStringAsFixed(1)} GB';
    final displayedMemory = _displayedMemory;
    final overLimit = displayedMemory > _freeMemory;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VersionSettingRow(
          title: l10n.launchSettingMemoryAutoTitle,
          description: l10n.launchSettingMemoryAutoDesc,
          controlMinWidth: 52,
          narrow: VersionSettingRow.isNarrowLayout(context),
          control: CuSwitch(
            value: _autoMemory,
            onChanged: (value) {
              setState(() {
                _launchOptions.autoMemory = value;
                config.save();
              });
            },
          ),
        ),
        CuExpand(
          expanded: !_autoMemory,
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.related),
            child: CuSlider(
              title: l10n.launchSettingMemoryLimitTitle,
              value: memoryValue,
              divisions: divisions,
              valueLabel: valueLabel,
              minLabel: '${memoryRankList.first} GB',
              maxLabel: '${memoryRankList[divisions]} GB',
              onChanged: (value) {
                setState(() {
                  final rank = (value * divisions).round().clamp(0, divisions);
                  _launchOptions.memory = Memory(
                    bytes: (memoryRankList[rank] * GB).toInt(),
                  );
                  config.save();
                });
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.tight,
            children: [
              MemoryUsageBar(
                totalGB: _totalMemory.inGB,
                usedGB: (_totalMemory - _freeMemory).inGB,
                allocatedGB: displayedMemory.inGB,
              ),
              CuExpand(
                expanded: overLimit,
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.inline),
                  child: Text(
                    l10n.launchSettingMemoryExceedWarning(
                      _freeMemory.inGB.toStringAsFixed(1),
                    ),
                    style: textTheme.bodySmall?.copyWith(color: colors.error),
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

/// 独立的 JVM 虚拟机参数设置卡片（保留供外部复用）
class JvmArgsSettingCard extends StatefulWidget {
  const JvmArgsSettingCard({
    super.key,
    required this.enterKey,
    required this.order,
    required this.enterEpoch,
  });

  final String enterKey;
  final int order;
  final int enterEpoch;

  @override
  State<JvmArgsSettingCard> createState() => _JvmArgsSettingCardState();
}

class _JvmArgsSettingCardState extends State<JvmArgsSettingCard> {
  JavaOptions get _javaOptions => config.setting.launchOptions.javaOptions;

  late final TextEditingController _controller = TextEditingController(
    text: _javaOptions.jvmParameter,
  );

  void _persist() {
    final text = _controller.text;
    if (_javaOptions.jvmParameter == text) return;
    _javaOptions.jvmParameter = text;
    config.save();
  }

  @override
  void dispose() {
    _persist();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return VersionSettingCard(
      enterKey: widget.enterKey,
      order: widget.order,
      enterEpoch: widget.enterEpoch,
      title: l10n.launchSettingJvmArgsTitle,
      subtitle: l10n.mrJvmArgsCardSubtitle,
      showDividers: false,
      children: [
        VersionSettingRow(
          title: l10n.launchSettingJvmArgsTitle,
          description: l10n.launchSettingJvmArgsDesc,
          stacked: true,
          narrow: VersionSettingRow.isNarrowLayout(context),
          control: CuTextField(
            controller: _controller,
            hint: l10n.launchSettingJvmArgsHint,
            maxLines: 3,
            minLines: 3,
            onSubmitted: (_) => _persist(),
          ),
        ),
      ],
    );
  }
}
