import 'package:copper_launcher/ui/components/panel/content_panel_module.dart';
import 'package:copper_launcher/ui/components/panel/list_content_panel.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';

import 'package:flutter/material.dart';

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListContentPanel(
      items: [
        ContentPanelModule(title: '帮助', child: Text('todo 帮助')),
        // 竖屏底部浮岛占位：滚到底时最后一块不会被导航岛压住
        const ShellBottomNavSpacer(),
      ],
    );
  }
}
