import 'package:copper_launcher/domain/crash/crash_diagnosis.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/log.dart';

/// 业务层反馈语气（与 UI 层 `CuNoticeTone` 一一对应，避免 domain 反向依赖 UI）
enum FeedbackTone { info, success, warning, danger }

/// 业务层语义图标（由 UI 适配器映射到具体 `CuIcons` / Material 图标）
enum FeedbackIcon {
  info,
  success,
  warning,
  error,
  close,
  check,
  checkBox,
  download,
  folder,
  mod,
  personAdd,
  mail,
  hourglass,
  extensionOff,
  systemUpdate,
}

/// 业务层系统通知上的交互动作
class FeedbackAction {
  const FeedbackAction({
    required this.label,
    required this.onTap,
    this.icon,
    this.dismissOnTap = true,
  });

  final String label;
  final void Function() onTap;
  final FeedbackIcon? icon;
  final bool dismissOnTap;
}

/// 业务层发出的系统通知数据对象
class FeedbackNotice {
  const FeedbackNotice({
    required this.title,
    this.content,
    this.tone = FeedbackTone.info,
    this.icon,
    this.action,
    this.groupKey,
    this.sticky = false,
    this.duration,
    this.writeLog,
  });

  final String title;
  final String? content;
  final FeedbackTone tone;
  final FeedbackIcon? icon;
  final FeedbackAction? action;
  final String? groupKey;
  final bool sticky;
  final Duration? duration;
  final bool? writeLog;
}

/// 业务层统一反馈与轻量路由出口
///
/// - 应用启动时由 UI 层通过 `registerDomainFeedbackBridge()` 注入真正渲染器
/// - 无 UI 形态（后台服务 / 快捷触发 / 单元测试）下默认静默降级到日志，不依赖 Widget 树
class AppFeedback {
  AppFeedback._();

  static void Function(FeedbackNotice notice)? handler;
  static void Function(String route, {Object? arguments})? navigator;
  static void Function()? taskDrawerOpener;
  static void Function({
    required CrashDiagnosis diagnosis,
    String? dataDirPath,
    String? crashReportPath,
  })?
  crashDiagnosisOpener;
  static Future<bool?> Function({
    required String title,
    required String message,
    String? confirmLabel,
    String? cancelLabel,
    bool dangerConfirm,
  })?
  warningConfirmer;

  static void notify({
    required String title,
    String? content,
    FeedbackTone tone = FeedbackTone.info,
    FeedbackIcon? icon,
    FeedbackAction? action,
    String? groupKey,
    bool sticky = false,
    Duration? duration,
    bool? writeLog,
  }) {
    final notice = FeedbackNotice(
      title: title,
      content: content,
      tone: tone,
      icon: icon,
      action: action,
      groupKey: groupKey,
      sticky: sticky,
      duration: duration,
      writeLog: writeLog,
    );
    final sink = handler;
    if (sink != null) {
      sink(notice);
      return;
    }
    if (writeLog == false) return;
    final text = [
      title,
      content,
    ].whereType<String>().where((s) => s.isNotEmpty).join('：');
    if (text.isNotEmpty) {
      addLog(
        tone == FeedbackTone.danger
            ? .error
            : tone == FeedbackTone.warning
            ? .warning
            : .info,
        removeNewlines(text),
        tag: 'Feedback',
      );
    }
  }

  static void navigate(String route, {Object? arguments}) {
    navigator?.call(route, arguments: arguments);
  }

  static void openTaskDrawer() {
    taskDrawerOpener?.call();
  }

  /// 打开崩溃诊断详情弹窗；未注册桥接时回退到任务日志抽屉
  static void openCrashDiagnosis({
    required CrashDiagnosis diagnosis,
    String? dataDirPath,
    String? crashReportPath,
  }) {
    final opener = crashDiagnosisOpener;
    if (opener != null) {
      opener(
        diagnosis: diagnosis,
        dataDirPath: dataDirPath,
        crashReportPath: crashReportPath,
      );
      return;
    }
    taskDrawerOpener?.call();
  }

  /// 询问用户危险/警告确认；无可用 UI 上下文或未注册桥接时返回 null
  static Future<bool?> confirmWarning({
    required String title,
    required String message,
    String? confirmLabel,
    String? cancelLabel,
    bool dangerConfirm = false,
  }) {
    final fn = warningConfirmer;
    if (fn == null) return Future<bool?>.value(null);
    return fn(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      dangerConfirm: dangerConfirm,
    );
  }
}
