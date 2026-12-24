import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

/// 通用标签输入对话框：title / label / 默认值 / 校验器
///
/// 用于录入版本 tag、目录（分类）名称等；[validate] 返回错误文案或 null，
/// 输入中实时校验，确定按钮在校验通过前不可提交
class TagInputDialog extends StatefulWidget {
  final String title;
  final String label;
  final String defaultText;
  final String? Function(String tag) validate;
  final bool tintedFooter;

  const TagInputDialog({
    super.key,
    required this.title,
    required this.label,
    required this.defaultText,
    required this.validate,
    this.tintedFooter = false,
  });

  @override
  State<TagInputDialog> createState() => _TagInputDialogState();
}

class _TagInputDialogState extends State<TagInputDialog> {
  late final TextEditingController controller;
  String? error;

  @override
  void initState() {
    super.initState();
    controller = TextEditingController(text: widget.defaultText);
    error = widget.validate(controller.text);
    controller.addListener(() {
      setState(() => error = widget.validate(controller.text));
    });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final insets = MediaQuery.viewInsetsOf(context);
    final horizontalInset = size.width < 600
        ? CuSpace.lg
        : CuSpace.xl;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalInset,
        CuSpace.xl,
        horizontalInset,
        CuSpace.xl + insets.bottom,
      ),
      child: Center(
        child: Material(
          type: MaterialType.transparency,
          child: CuDialog<String>(
            kind: CuDialogKind.confirm,
            title: widget.title,
            maxWidth: 420,
            tintedFooter: widget.tintedFooter,
            content: CuTextField(
              label: widget.label,
              error: error,
              controller: controller,
            ),
            actions: [
              CuDialogAction<String>(label: (context.maybeL10n ?? AppL10n.current).commonCancel),
              CuDialogAction<String>(
                label: (context.maybeL10n ?? AppL10n.current).commonConfirm,
                style: CuDialogActionStyle.primary,
                enabled: error == null,
                value: controller.text,
              ),
            ],
          ),
        ),
      ),
    );
  }
}