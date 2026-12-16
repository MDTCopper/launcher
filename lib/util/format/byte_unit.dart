// ignore_for_file: constant_identifier_names

const B = 1;
const KB = B * 1024;
const MB = KB * 1024;
const GB = MB * 1024;

/// 字节数转短文本：按 B / KB / MB / GB 逐级取整，默认一位小数
///
/// 例：`formatBytes(0)` → `0B`、`formatBytes(1536)` → `1.5KB`、`formatBytes(3 * GB)` → `3.0GB`
///
/// 只管显示、保持短（不补空格、不做千位分隔），方便塞进状态行与列表
String formatBytes(int bytes, {int decimals = 1}) {
  if (bytes >= GB) return '${(bytes / GB).toStringAsFixed(decimals)}GB';
  if (bytes >= MB) return '${(bytes / MB).toStringAsFixed(decimals)}MB';
  if (bytes >= KB) return '${(bytes / KB).toStringAsFixed(decimals)}KB';
  return '${bytes}B';
}

/// 统一传输字节格式（带半角空格，便于任务卡片与速率排版对齐）
///
/// 例：`formatTransferSize(14 * MB)` → `14.0 MB`、`formatTransferSize(1536)` → `1.5 KB`
String formatTransferSize(int bytes, {int decimals = 1}) {
  final safe = bytes < 0 ? 0 : bytes;
  if (safe >= GB) return '${(safe / GB).toStringAsFixed(decimals)} GB';
  if (safe >= MB) return '${(safe / MB).toStringAsFixed(decimals)} MB';
  if (safe >= KB) return '${(safe / KB).toStringAsFixed(decimals)} KB';
  return '$safe B';
}

/// 统一传输速率格式：`6.8 MB/s`
String formatTransferSpeed(int bytesPerSecond, {int decimals = 1}) {
  return '${formatTransferSize(bytesPerSecond, decimals: decimals)}/s';
}

/// 统一传输进度摘要：
/// - 已知总量 + 有速率：`14.0 MB / 22.0 MB · 6.8 MB/s`
/// - 已知总量无速率：`14.0 MB / 22.0 MB`
/// - 未知总量 + 有速率：`14.0 MB · 6.8 MB/s`
/// - 仅已传字节：`14.0 MB`
String formatTransferProgress({
  required int doneBytes,
  int totalBytes = 0,
  int? bytesPerSecond,
  int decimals = 1,
}) {
  final doneText = formatTransferSize(doneBytes, decimals: decimals);
  final sizePart = totalBytes > 0
      ? '$doneText / ${formatTransferSize(totalBytes, decimals: decimals)}'
      : doneText;
  if (bytesPerSecond != null && bytesPerSecond > 0) {
    return '$sizePart · ${formatTransferSpeed(bytesPerSecond, decimals: decimals)}';
  }
  return sizePart;
}
